# frozen_string_literal: true

require 'active_support'
require 'active_support/core_ext/object/blank'
require 'active_support/time'
require 'dynamic_scope/version'
require 'dynamic_scope/error'
require 'dynamic_scope/processor'
require 'dynamic_scope/model'

ActiveSupport.on_load(:active_record) { include DynamicScope::Model }
