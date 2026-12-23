class DynamicScope::Query
  class UnknownKey < DynamicScope::Error; end
  class MissingRequiredKey < DynamicScope::Error; end
  class UnallowedOperator < DynamicScope::Error; end
  class InvalidValue < DynamicScope::Error; end
  class UnsupportedType < DynamicScope::Error; end

  REQUIRED_KEYS = [:key, :operator, :value].freeze

  SUPPORTED_TYPES = [:integer, :string, :enum, :year, :month, :date, :date_future, :datetime, :boolean].freeze

  OPERATORS = {
    integer:     [:eq, :not_eq, :gteq, :lteq, :in, :not_in],
    string:      [:matches, :does_not_match, :begins_with, :ends_with, :eq, :not_eq],
    enum:        [:eq, :not_eq, :in, :not_in],
    year:        [:eq, :gteq, :lteq],
    month:       [:eq, :gteq, :lteq, :eq_since, :gteq_since, :lteq_since],
    date:        [:eq, :gteq, :lteq],
    date_future: [:eq, :gteq, :lteq],
    datetime:    [:eq, :gteq, :lteq],
    boolean:     [:eq, :not_eq]
  }.freeze

  LIST_OPERATORS = [:in, :not_in].freeze
  NEGATIVE_OPERATORS = [:not_eq, :does_not_match, :not_in].freeze

  TRUE_VALUES = ['1', 'true', true].freeze
  FALSE_VALUES = ['0', 'false', false].freeze
  LIKE_PATTERNS = { matches: '%%%s%%', does_not_match: '%%%s%%', begins_with: '%s%%', ends_with: '%%%s' }.freeze
  LIKE_ESCAPE = '\\'.freeze

  attr_accessor :query, :config

  def initialize(_scope, _query, _config)
    @query = _query
    @config = _config

    check_query_for_missing_keys!
    raise UnknownKey, "Query (#{@query}) has unknown key: #{query_key}" unless query_config

    @scope = query_config[:relation].present? ? _scope.joins(query_config[:relation]) : _scope
  end

  def query_config
    @config[query_key]
  end

  def arel_query
    arel = scope_klass.arel_table[attribute_name]
    aq = like? ? arel.send(like_operator, like_pattern, LIKE_ESCAPE) : arel.send(operator, value_for_arel)
    if TRUE_VALUES.include?(param(:null) || query_config[:null]) and NEGATIVE_OPERATORS.include?(operator)
      aq = aq.or(arel.eq(nil))
    end
    aq
  end

  def scope
    return if raw_value.to_s.strip.empty?
    return @scope.where(arel_query) unless custom_scope?

    custom_scope = ungrouped(scope_klass.send(custom_scope_name, operator, value))
    query_config[:relation] && custom_scope ? @scope.merge(custom_scope) : custom_scope
  end

  def operator
    oper = param(:operator).to_s.to_sym
    if OPERATORS[type].include?(oper)
      oper
    else
      raise UnallowedOperator, "Query (#{@query}) has unallowed operator: #{oper}"
    end
  end

  def attribute_name
    (query_config[:attribute_name] || query_key).to_sym
  end

  def raw_value
    query_config[:value].is_a?(Proc) ? query_config[:value].call(param(:value)) : param(:value)
  end

  def value
    invalid_value! if raw_value.respond_to?(:each)

    case type
    when :string, :year, :month then raw_value.to_s
    when :integer then integer_value
    when :enum then enum_value
    when :date, :date_future then Date.parse(raw_value.to_s)
    when :datetime then datetime_value
    when :boolean then boolean_value
    end
  rescue Date::Error
    invalid_value!
  end

  # Text without a number is 0, as in String#to_i.
  def integer_value
    text = raw_value.to_s
    return text.to_i unless text.include?(',')

    list_operator? ? text.split(',').map(&:to_i) : invalid_value!
  end

  # A custom scope receives the text as it came, also for a list.
  def enum_value
    unknown = enum_list - allowed_values
    invalid_value!(unknown.join(', ')) if unknown.any?

    raw_value.to_s
  end

  # "a,b" is a list of two values. "a\\,b" is one value with a comma.
  def enum_list
    text = raw_value.to_s
    return [text] if allowed_values.include?(text)

    text.split(/(?<!\\),/).map { |item| item.gsub('\\,', ',') }
  end

  def boolean_value
    return true if TRUE_VALUES.include?(raw_value)
    return false if FALSE_VALUES.include?(raw_value)

    invalid_value!
  end

  # Time.zone.parse returns nil for text without a date, and raises ArgumentError for an invalid date.
  def datetime_value
    zone = Time.zone || ActiveSupport::TimeZone['UTC']
    zone.parse(raw_value.to_s) || invalid_value!
  rescue ArgumentError
    invalid_value!
  end

  def value_for_arel
    checked = value
    type == :enum && list_operator? ? enum_list : checked
  end

  def list_operator?
    LIST_OPERATORS.include?(operator)
  end

  def like?
    LIKE_PATTERNS.key?(operator)
  end

  # SQLite has no default escape character, so the query names it.
  def like_pattern
    format(LIKE_PATTERNS[operator], scope_klass.sanitize_sql_like(value, LIKE_ESCAPE))
  end

  def type
    t = query_config[:type]&.to_sym
    unless SUPPORTED_TYPES.include?(t)
      raise UnsupportedType, "Config (#{query_config}) has unsupported type: #{t}"
    end
    t
  end

  def scope_klass
    @scope_klass ||=
      if query_config[:relation]
        resolve_relation(@scope.klass, query_config[:relation])
      else
        @scope.klass
      end
  end

  def like_operator
    operator == :does_not_match ? :does_not_match : :matches
  end

  private

  # Works for symbols, strings and Rails parameters.
  def param(name)
    @query[name].nil? ? @query[name.to_s] : @query[name]
  end

  def invalid_value!(invalid = raw_value)
    raise InvalidValue, "Query (#{@query}) has invalid value: #{invalid}"
  end

  # The joins and conditions of other filters would change what a GROUP BY counts, so a grouped
  # scope becomes a subquery.
  def ungrouped(custom_scope)
    return custom_scope if custom_scope.nil? || custom_scope.group_values.empty?

    primary_key = scope_klass.primary_key
    scope_klass.where(primary_key => custom_scope.except(:order, :limit, :offset).select(primary_key))
  end

  def resolve_relation(klass, relation)
    if relation.is_a?(Hash)
      resolve_relation(klass.reflect_on_association(relation.first.first).klass, relation.first.last)
    elsif relation.is_a?(Symbol)
      klass.reflect_on_association(relation).klass
    else
      raise
    end
  end

  def allowed_values
    query_config[:values] || []
  end

  def check_query_for_missing_keys!
    if missing_required_keys.length > 0
      raise MissingRequiredKey, "Query (#{@query}) has missing keys: #{missing_required_keys}"
    end
  end

  def missing_required_keys
    @query.respond_to?(:keys) ? REQUIRED_KEYS - @query.keys.map(&:to_sym) : REQUIRED_KEYS
  end

  def query_key
    param(:key).to_s.to_sym
  end

  def custom_scope?
    query_config[:scope].present?
  end

  def custom_scope_name
    if query_config[:scope].is_a?(Symbol) || query_config[:scope].is_a?(String)
      query_config[:scope]
    else
      query_key
    end
  end
end
