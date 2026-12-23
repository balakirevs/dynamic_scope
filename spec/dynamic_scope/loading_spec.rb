require 'spec_helper'
require 'open3'

RSpec.describe 'loading the gem' do
  def ruby(code)
    output, status = Open3.capture2e(RbConfig.ruby, '-Ilib', '-e', "require 'bundler/setup'; #{code}")
    raise output unless status.success?

    output.strip
  end

  it 'adds dynamic_scope to every model' do
    code = "require 'active_record'; require 'dynamic_scope'; print ActiveRecord::Base.respond_to?(:dynamic_scope)"

    expect(ruby(code)).to eq('true')
  end

  it 'does nothing when ActiveRecord is loaded later (bug in 0.5.4)' do
    code = "require 'dynamic_scope'; require 'active_record'; print ActiveRecord::Base.respond_to?(:dynamic_scope)"

    expect(ruby(code)).to eq('false')
  end
end
