require 'dynamic_scope/query'

# Combines all filters of a request into one relation.
class DynamicScope::Processor
  CONDITIONS = %i[where having].freeze

  def initialize(relation, params, config)
    @relation = relation
    @params = params
    @config = config
  end

  # Relation#and refuses relations with different joins, includes or groups. So the first step
  # collects these from all filters, and the second step adds the conditions.
  def scope
    scopes = @params.values.filter_map { |query| DynamicScope::Query.new(@relation, query, @config).scope }
    combined = scopes.reduce(@relation.distinct) { |memo, scope| memo.merge(scope.except(*CONDITIONS)) }
    without_conditions = combined.except(*CONDITIONS)

    scopes.reduce(combined) { |memo, scope| memo.and(without_conditions.merge(scope.only(*CONDITIONS))) }
  end
end
