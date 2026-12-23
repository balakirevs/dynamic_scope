# frozen_string_literal: true

require_relative 'lib/dynamic_scope/version'

Gem::Specification.new do |spec|
  spec.name = 'dynamic_scope'
  spec.version = DynamicScope::Version::VERSION
  spec.authors = ['Aleksandr Balakiriev']
  spec.email = ['balakirevs@i.ua']
  spec.summary = 'Builds ActiveRecord queries from filter parameters'
  spec.description = 'Checks the filter parameters of a request against a config and turns them into an ' \
                     'ActiveRecord relation. Supports typed operators, associations and custom scopes.'
  spec.homepage = 'https://github.com/balakirevs/dynamic_scope'
  spec.license = 'MIT'

  spec.metadata = {
    'source_code_uri' => spec.homepage,
    'changelog_uri' => "#{spec.homepage}/blob/master/CHANGELOG.md",
    'bug_tracker_uri' => "#{spec.homepage}/issues",
    'rubygems_mfa_required' => 'true'
  }

  spec.required_ruby_version = '>= 3.3'

  spec.files = Dir['lib/**/*.rb', 'CHANGELOG.md', 'LICENSE.txt', 'README.md']

  spec.add_dependency 'activerecord', '>= 8.1', '< 9'
  spec.add_dependency 'activesupport', '>= 8.1', '< 9'
end
