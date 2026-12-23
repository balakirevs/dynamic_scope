# frozen_string_literal: true

require 'dynamic_scope/custom_scope'
require 'dynamic_scope/value'

module DynamicScope
  # One filter of a request. Checks it against the config and turns it into a relation.
  class Query
    class UnknownKey < Error; end
    class MissingRequiredKey < Error; end
    class UnallowedOperator < Error; end
    class InvalidValue < Error; end
    class UnsupportedType < Error; end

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

    NEGATIVE_OPERATORS = %i[not_eq does_not_match not_in].freeze
    SINCE_OPERATORS = %i[eq_since gteq_since lteq_since].freeze

    LIKE_PATTERNS = { matches: '%%%s%%', does_not_match: '%%%s%%', begins_with: '%s%%', ends_with: '%%%s' }.freeze
    LIKE_ESCAPE = '\\'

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

    def value
      @value ||= Value.new(@raw_value, type: type, operator: operator, allowed: @config[:values])
    end

    def condition
      check_column!
      check_range!

      include_null? ? comparison.or(column.eq(nil)) : comparison
    end

    def comparison
      return column.public_send(operator, value.for_column) unless LIKE_PATTERNS.key?(operator)

      column.public_send(like_operator, like_pattern, LIKE_ESCAPE)
    end

    def like_operator
      operator == :does_not_match ? :does_not_match : :matches
    end

    # SQLite has no default escape character, so the query names it.
    def like_pattern
      format(LIKE_PATTERNS[operator], model.sanitize_sql_like(value.cast, LIKE_ESCAPE))
    end

    def include_null?
      NEGATIVE_OPERATORS.include?(operator) && Value::TRUE_VALUES.include?(param(:null) || @config[:null])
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

    # ActiveRecord finds nothing for a number that is too large for the column, even with not_eq.
    def check_range!
      return unless %i[integer year].include?(type)

      column_type = model.type_for_attribute(column_name)
      too_large = Array(value.for_column).reject { |number| column_type.serializable?(number) }
      raise InvalidValue, "Invalid #{type}: #{too_large.join(', ')}" if too_large.any?
    end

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
      scope = CustomScope.new(model, name, @relation).call(operator, value.cast)

      @config[:relation] && scope ? relation_with_join.merge(scope) : scope
    end
  end
end
