# -*- encoding: utf-8 -*-
$:.push File.expand_path("../lib", __FILE__)
require "dynamic_scope/version"

Gem::Specification.new do |s|
  s.name        = "dynamic_scope"
  s.version     = DynamicScope::Version::VERSION
  s.authors     = ["Aleksandr Balakiriev"]
  s.email       = ["balakirevs@i.ua"]
  s.homepage    = ""
  s.summary     = %q{Dynamic scope for rails}
  s.description = %q{Helpers and angular module to make fancy dynamic scopes with arel.}

  s.required_ruby_version = ">= 3.2.0"

  s.files       = `git ls-files -z`.split("\x0").reject do |f|
    f.match(%r{^(test|spec|features)/})
  end
  s.bindir       = "exe"
  s.executables  = s.files.grep(%r{^exe/}) { |f| File.basename(f) }
  s.require_paths = ["lib"]

  s.add_dependency('sass-rails', '>= 6.0')
  s.add_dependency('coffee-rails', '>= 5.0')
  s.add_dependency('i18n-js', '~> 3.9.2')

  s.add_development_dependency "rspec", "~> 3.13"
  s.add_development_dependency "rails", ">= 8.0"
end
