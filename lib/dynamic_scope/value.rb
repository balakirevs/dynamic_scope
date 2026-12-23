# frozen_string_literal: true

module DynamicScope
  # The value of a filter, read as the type in the config.
  class Value
    LIST_OPERATORS = %i[in not_in].freeze
    TRUE_VALUES = ['1', 'true', true].freeze
    FALSE_VALUES = ['0', 'false', false].freeze

    def initialize(raw, type:, operator:, allowed: nil)
      @raw = raw
      @type = type
      @operator = operator
      @allowed = allowed || []
    end

    # What a custom scope receives. A list of enum values stays the text that came in.
    def cast
      invalid! if @raw.respond_to?(:each)

      case @type
      when :integer then integer
      when :enum then enum
      when :date, :date_future then date
      when :datetime then datetime
      when :boolean then boolean
      else text
      end
    end

    # What a column is compared with.
    def for_column
      cast.then { |value| @type == :enum && list? ? enum_list : value }
    end

    private

    def text
      @raw.to_s
    end

    def list?
      LIST_OPERATORS.include?(@operator)
    end

    # Text without a number is 0, as in String#to_i.
    def integer
      return text.to_i unless text.include?(',')

      list? ? text.split(',').map(&:to_i) : invalid!
    end

    def enum
      unknown = enum_list - @allowed
      unknown.empty? ? text : invalid!(unknown.join(', '))
    end

    # "a,b" is a list of two values. "a\,b" is one value with a comma.
    def enum_list
      return [text] if @allowed.include?(text)

      text.split(/(?<!\\),/).map { |item| item.gsub('\,', ',') }
    end

    def date
      Date.parse(text)
    rescue ArgumentError
      invalid!
    end

    # Time.zone.parse returns nil for text without a date, and raises ArgumentError for an invalid date.
    def datetime
      zone = Time.zone || ActiveSupport::TimeZone['UTC']
      zone.parse(text) || invalid!
    rescue ArgumentError
      invalid!
    end

    def boolean
      return true if TRUE_VALUES.include?(@raw)
      return false if FALSE_VALUES.include?(@raw)

      invalid!
    end

    def invalid!(invalid = @raw)
      raise Query::InvalidValue, "Invalid #{@type}: #{invalid}"
    end
  end
end
