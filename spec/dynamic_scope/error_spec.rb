# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DynamicScope::Error do
  def raise_query_error(name, message)
    raise_error(DynamicScope::Query.const_get(name), message)
  end

  it 'is a StandardError, and every error of the gem inherits from it' do
    expect(described_class).to be < StandardError

    %i[UnknownKey MissingRequiredKey UnallowedOperator InvalidValue UnsupportedType].each do |name|
      expect(DynamicScope::Query.const_get(name)).to be < described_class
    end
  end

  it 'reports a key that the config does not have' do
    expect { filter([:unknown, :eq, '1']) }.to raise_query_error(:UnknownKey, /unknown/)
    expect { filter([nil, :eq, '1']) }.to raise_query_error(:UnknownKey, /has unknown key/)
  end

  it 'reports a missing config' do
    expect { Document.dynamic_scope(filters([:size, :eq, '1'])) }.to raise_query_error(:UnknownKey, /size/)
  end

  it 'reports missing parts of a filter' do
    ['size', nil, {}, { key: 'size' }].each do |incomplete|
      expect { Document.dynamic_scope({ '0' => incomplete }, FilterHelpers::CONFIG) }
        .to raise_query_error(:MissingRequiredKey, /operator.*value/)
    end
    expect { Document.dynamic_scope('size', FilterHelpers::CONFIG) }.to raise_query_error(:MissingRequiredKey, /size/)
  end

  it 'reports an operator that the type does not support' do
    expect { filter([:size, :matches, '1']) }.to raise_query_error(:UnallowedOperator, /matches/)
    expect { filter([:size, nil, '1']) }.to raise_query_error(:UnallowedOperator, /unallowed operator/)
  end

  it 'reports an enum value that is not in the config' do
    expect { filter([:kind, :eq, 'letter']) }.to raise_query_error(:InvalidValue, /letter/)
    expect { filter([:kind, :in, 'bill,letter']) }.to raise_query_error(:InvalidValue, /letter/)
  end

  it 'reports a value that is an array or a hash' do
    [%w[bill offer], { 'a' => 'bill' }].each do |value|
      %i[name size kind important signed_on].each do |key|
        expect { filter([key, :eq, value]) }.to raise_query_error(:InvalidValue, /bill/)
      end
    end
  end

  it 'reports an invalid date' do
    expect { filter([:signed_on, :eq, '2026-13-45']) }.to raise_query_error(:InvalidValue, /2026-13-45/)
    expect { filter([:due_at, :eq, '2026-13-45']) }.to raise_query_error(:InvalidValue, /2026-13-45/)
    expect { filter([:signed_on, :eq, '2' * 200]) }.to raise_query_error(:InvalidValue, /222/)
    expect { filter([:due_at, :eq, 'soon']) }.to raise_query_error(:InvalidValue, /soon/)
  end

  it 'reports a type that does not exist' do
    expect { filter([:price, :eq, '1']) }.to raise_query_error(:UnsupportedType, /money/)
  end
end
