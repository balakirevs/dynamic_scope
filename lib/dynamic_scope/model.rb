# Adds dynamic_scope and dynamic_scope_config to every ActiveRecord model.
module DynamicScope::Model
  extend ActiveSupport::Concern

  included do
    class_attribute :dynamic_scope_config
  end

  class_methods do
    def dynamic_scope(query, config = nil)
      config ||= self.dynamic_scope_config
      scope = DynamicScope::Processor.new(all, query, config).scope
      all.joins(scope.joins_values).distinct
         .includes(scope.includes_values)
         .and(scope.distinct)
    end
  end
end
