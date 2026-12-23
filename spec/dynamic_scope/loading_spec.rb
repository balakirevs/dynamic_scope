# frozen_string_literal: true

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

  it 'adds dynamic_scope to every model when ActiveRecord is loaded later' do
    code = "require 'dynamic_scope'; require 'active_record'; print ActiveRecord::Base.respond_to?(:dynamic_scope)"

    expect(ruby(code)).to eq('true')
  end

  it 'does not load ActiveRecord::Base itself' do
    code = "require 'active_record'; require 'dynamic_scope'; print ActiveRecord.autoload?(:Base).inspect"

    expect(ruby(code)).to eq('"active_record/base"')
  end
end
