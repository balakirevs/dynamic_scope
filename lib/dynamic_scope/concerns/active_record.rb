require 'active_support/concern'

module DynamicScope::Concerns::ActiveRecord
  extend ActiveSupport::Concern

  included do
    class_attribute :dynamic_scope_config
  end

  module ClassMethods
    def dynamic_scope(query, config = nil)
      config ||= self.dynamic_scope_config
      scope = DynamicScope::Processor.new(all, query, config).scope
      all.joins(scope.joins_values).distinct
         .includes(scope.includes_values)
         .and(scope.distinct)
    end
  end
end
