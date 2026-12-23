# Adds dynamic_scope and dynamic_scope_config to every ActiveRecord model.
module DynamicScope::Model
  extend ActiveSupport::Concern

  included do
    class_attribute :dynamic_scope_config
  end

  class_methods do
    def dynamic_scope(params, config = nil)
      DynamicScope::Processor.new(all, params, config || dynamic_scope_config).scope
    end
  end
end
