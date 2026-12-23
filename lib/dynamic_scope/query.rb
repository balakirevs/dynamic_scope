# One filter of a request. Checks it against the config and turns it into a relation.
class DynamicScope::Query
  class UnknownKey < DynamicScope::Error; end
  class MissingRequiredKey < DynamicScope::Error; end
  class UnallowedOperator < DynamicScope::Error; end
  class InvalidValue < DynamicScope::Error; end
  class UnsupportedType < DynamicScope::Error; end

  REQUIRED_KEYS = %i[key operator value].freeze

  OPERATORS = {
    integer: %i[eq not_eq gteq lteq in not_in],
    string: %i[matches does_not_match begins_with ends_with eq not_eq],
    enum: %i[eq not_eq in not_in],
    year: %i[eq gteq lteq],
    month: %i[eq gteq lteq eq_since gteq_since lteq_since],
    date: %i[eq gteq lteq],
    date_future: %i[eq gteq lteq],
    datetime: %i[eq gteq lteq],
    boolean: %i[eq not_eq]
  }.freeze

  LIST_OPERATORS = %i[in not_in].freeze
  NEGATIVE_OPERATORS = %i[not_eq does_not_match not_in].freeze
  SINCE_OPERATORS = %i[eq_since gteq_since lteq_since].freeze

  LIKE_PATTERNS = { matches: '%%%s%%', does_not_match: '%%%s%%', begins_with: '%s%%', ends_with: '%%%s' }.freeze
  LIKE_ESCAPE = '\\'.freeze

  TRUE_VALUES = ['1', 'true', true].freeze
  FALSE_VALUES = ['0', 'false', false].freeze
  DATE_COLUMNS = %i[date datetime timestamp timestamptz].freeze

  def initialize(relation, query, config)
    @relation = relation
    @query = query
    check_required_keys!

    @key = param(:key).to_s.to_sym
    @config = config[@key] || raise(UnknownKey, "Query (#{query}) has unknown key: #{@key}")
    @raw_value = @config[:value].is_a?(Proc) ? @config[:value].call(param(:value)) : param(:value)
  end

  # Returns nil when there is nothing to filter.
  def scope
    return if @raw_value.to_s.strip.empty?

    @config[:scope].present? ? custom_scope : relation_with_join.where(condition)
  end

  private

  # Works for symbols, strings and Rails parameters.
  def param(name)
    @query[name].nil? ? @query[name.to_s] : @query[name]
  end

  def check_required_keys!
    missing = @query.respond_to?(:keys) ? REQUIRED_KEYS - @query.keys.map(&:to_sym) : REQUIRED_KEYS
    raise MissingRequiredKey, "Query (#{@query.inspect}) has missing keys: #{missing.join(', ')}" if missing.any?
  end

  def type
    @type ||= @config[:type]&.to_sym.tap do |type|
      raise UnsupportedType, "Key #{@key} has unsupported type: #{type.inspect}" unless OPERATORS.key?(type)
    end
  end

  def operator
    @operator ||= param(:operator).to_s.to_sym.tap do |operator|
      next if OPERATORS[type].include?(operator)

      raise UnallowedOperator, "Query (#{@query}) has unallowed operator: #{operator}"
    end
  end

  def list_operator?
    LIST_OPERATORS.include?(operator)
  end

  # --- Values

  def value
    invalid_value! if @raw_value.respond_to?(:each)

    case type
    when :string, :year, :month then @raw_value.to_s
    when :integer then integer_value
    when :enum then enum_value
    when :date, :date_future then date_value
    when :datetime then datetime_value
    when :boolean then boolean_value
    end
  end

  # Text without a number is 0, as in String#to_i.
  def integer_value
    text = @raw_value.to_s
    return text.to_i unless text.include?(',')

    list_operator? ? text.split(',').map(&:to_i) : invalid_value!
  end

  # A custom scope receives the text as it came, also for a list.
  def enum_value
    unknown = enum_list - allowed_values
    invalid_value!(unknown.join(', ')) if unknown.any?

    @raw_value.to_s
  end

  # "a,b" is a list of two values. "a\,b" is one value with a comma.
  def enum_list
    text = @raw_value.to_s
    return [text] if allowed_values.include?(text)

    text.split(/(?<!\\),/).map { |item| item.gsub('\,', ',') }
  end

  def allowed_values
    @config[:values] || []
  end

  def date_value
    Date.parse(@raw_value.to_s)
  rescue ArgumentError
    invalid_value!
  end

  # Time.zone.parse returns nil for text without a date, and raises ArgumentError for an invalid date.
  def datetime_value
    zone = Time.zone || ActiveSupport::TimeZone['UTC']
    zone.parse(@raw_value.to_s) || invalid_value!
  rescue ArgumentError
    invalid_value!
  end

  def boolean_value
    return true if TRUE_VALUES.include?(@raw_value)
    return false if FALSE_VALUES.include?(@raw_value)

    invalid_value!
  end

  def invalid_value!(invalid = @raw_value)
    raise InvalidValue, "Query (#{@query}) has invalid value: #{invalid}"
  end

  # --- Condition on a column

  def condition
    check_column!

    include_null? ? comparison.or(column.eq(nil)) : comparison
  end

  def comparison
    checked = value
    return column.public_send(like_operator, like_pattern, LIKE_ESCAPE) if LIKE_PATTERNS.key?(operator)

    column.public_send(operator, type == :enum && list_operator? ? enum_list : checked)
  end

  def like_operator
    operator == :does_not_match ? :does_not_match : :matches
  end

  # SQLite has no default escape character, so the query names it.
  def like_pattern
    format(LIKE_PATTERNS[operator], model.sanitize_sql_like(value, LIKE_ESCAPE))
  end

  def include_null?
    NEGATIVE_OPERATORS.include?(operator) && TRUE_VALUES.include?(param(:null) || @config[:null])
  end

  def column
    model.arel_table[column_name]
  end

  def column_name
    (@config[:attribute_name] || @key).to_sym
  end

  # A year or a month is compared as it is. That works for an integer or a string column, not for a date.
  def check_column!
    return unless %i[year month].include?(type)

    column_type = model.type_for_attribute(column_name).type
    if DATE_COLUMNS.include?(column_type)
      raise UnsupportedType, "Type #{type} needs a custom scope for the #{column_type} column #{column_name}"
    end
    return unless SINCE_OPERATORS.include?(operator)

    raise UnallowedOperator, "Operator #{operator} needs a custom scope for the column #{column_name}"
  end

  # --- Relation and custom scope

  # The model whose column or custom scope the filter uses.
  def model
    @model ||= related_model(@relation.klass, @config[:relation])
  end

  def related_model(model, relation)
    case relation
    when nil then model
    when Hash then related_model(related_model(model, relation.keys.first), relation.values.first)
    else model.reflect_on_association(relation).klass
    end
  end

  def relation_with_join
    @config[:relation] ? @relation.joins(@config[:relation]) : @relation
  end

  def custom_scope
    name = @config[:scope] == true ? @key : @config[:scope]
    scope = ungrouped(model.send(name, operator, value))

    @config[:relation] && scope ? relation_with_join.merge(scope) : scope
  end

  # The joins and conditions of other filters would change what a GROUP BY counts, so a grouped
  # scope becomes a subquery.
  def ungrouped(scope)
    return scope if scope.nil? || scope.group_values.empty?

    model.where(model.primary_key => scope.except(:order, :limit, :offset).select(model.primary_key))
  end
end
