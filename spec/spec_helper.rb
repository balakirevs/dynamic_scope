require 'bundler/setup'
Bundler.setup

require 'dynamic_scope'

Dir[File.dirname(__FILE__) + '/support/**/*.rb'].each { |f| require f }

RSpec.configure do |config|
end
