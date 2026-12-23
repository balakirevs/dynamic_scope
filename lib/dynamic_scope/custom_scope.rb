# frozen_string_literal: true

module DynamicScope
  # A scope of the application that a filter calls instead of comparing a column.
  class CustomScope
    def initialize(model, name, relation)
      @model = model
      @name = name
      @relation = relation
    end

    def call(operator, value)
      scope = @model.send(@name, operator, value)
      return scope if scope.nil? || scope.group_values.empty?

      subquery(scope)
    end

    private

    # The joins and conditions of other filters would change what a GROUP BY counts, so a grouped
    # scope becomes a subquery. HAVING may use a name from the scope's own SELECT. Then the subquery
    # keeps that SELECT and reads the primary key from its result.
    def subquery(scope)
      check_limit!(scope)
      grouped = scope.except(:order, :limit, :offset)
      grouped = @model.unscoped.from(grouped, @model.quoted_table_name) if grouped.select_values.any?

      @model.where(@model.primary_key => grouped.select(@model.arel_table[@model.primary_key]))
    end

    # The limit of the relation that the filters start from also shows up here. It still applies outside.
    def check_limit!(scope)
      own = %i[limit offset].select { |name| scope.values[name] && scope.values[name] != @relation.values[name] }
      return if own.empty?

      raise ArgumentError, "Scope #{@name} uses GROUP BY with #{own.join(' and ')}, which a filter cannot apply"
    end
  end
end
