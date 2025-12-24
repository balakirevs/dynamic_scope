require 'dynamic_scope/class_methods'

module DynamicScope
  module ActsAsDynamicallyScopable
    extend ActiveSupport::Concern

    module ClassMethods
      def acts_as_dynamically_scopable(config)
        class_eval do
          include DynamicScope::ActiveRecord::Concern
        end

        self.dynamic_scope_config = config
      end
    end
  end
end
