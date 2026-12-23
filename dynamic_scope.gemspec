# frozen_string_literal: true

require_relative 'lib/dynamic_scope/version'

Gem::Specification.new do |spec|
  spec.name = 'dynamic_scope'
  spec.version = DynamicScope::Version::VERSION
  spec.authors = ['Aleksandr Balakiriev']
  spec.email = ['balakirevs@i.ua']
  spec.summary = 'Builds ActiveRecord queries from filter parameters'

  spec.metadata['rubygems_mfa_required'] = 'true'

  spec.required_ruby_version = '>= 3.3'

  spec.files = Dir['lib/**/*.rb', 'README.md']

  spec.add_dependency 'activerecord', '>= 8.1', '< 9'
  spec.add_dependency 'activesupport', '>= 8.1', '< 9'
end
