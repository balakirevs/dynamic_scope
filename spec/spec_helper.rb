# frozen_string_literal: true

require 'bundler/setup'
require 'active_record'
require 'dynamic_scope'

require_relative 'support/database'
require_relative 'support/models'
require_relative 'support/filter_helpers'

RSpec.configure do |config|
  config.disable_monkey_patching!
  config.order = :random
  config.include FilterHelpers

  config.around do |example|
    ActiveRecord::Base.transaction do
      example.run
      raise ActiveRecord::Rollback
    end
  end
end
