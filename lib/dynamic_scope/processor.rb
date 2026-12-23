# frozen_string_literal: true

require 'dynamic_scope/query'

module DynamicScope
  # Combines all filters of a request into one relation.
  class Processor
    CONDITIONS = %i[where having].freeze

    def initialize(relation, params, config)
      @relation = relation
      @params = params
      @config = config || {}
    end

    # Relation#and refuses relations with different joins, includes or groups. So the first step
    # collects these from all filters, and the second step adds the conditions.
    def scope
      scopes = queries.filter_map(&:scope)
      combined = scopes.reduce(@relation.distinct) { |memo, scope| memo.merge(scope.except(*CONDITIONS)) }
      without_conditions = combined.except(*CONDITIONS)

      scopes.reduce(combined) { |memo, scope| memo.and(without_conditions.merge(scope.only(*CONDITIONS))) }
    end

    private

    def queries
      return [] if @params.blank?

      filters = @params.respond_to?(:values) ? @params.values : [@params]
      filters.map { |filter| Query.new(@relation, filter, @config) }
    end
  end
end
