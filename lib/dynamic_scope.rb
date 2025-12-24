require 'dynamic_scope/version'
require 'dynamic_scope/engine'
require 'dynamic_scope/processor'
require 'dynamic_scope/concerns'

if defined?(ActionView::Base)
  require 'dynamic_scope/view_helpers'
  ActionView::Base.send(:include, DynamicScope::ViewHelpers)
end

if defined?(ActiveRecord::Base)
  require 'dynamic_scope/concerns/active_record'
  ActiveRecord::Base.send(:include, DynamicScope::Concerns::ActiveRecord)
end
