require 'spec_helper'

RSpec.describe 'errors' do
  it 'names the problem' do
    incomplete = { '0' => { key: 'size' } }

    expect { Document.dynamic_scope(incomplete, FilterHelpers::CONFIG) }
      .to raise_error(DynamicScope::Query::MissingRequiredKey, /operator.*value/)
    expect { filter([:size, :matches, '1']) }.to raise_error(DynamicScope::Query::UnallowedOperator, /matches/)
    expect { filter([:kind, :eq, 'letter']) }.to raise_error(DynamicScope::Query::InvalidValue, /letter/)
    expect { filter([:price, :eq, '1']) }.to raise_error(DynamicScope::Query::UnsupportedType, /money/)
  end

  it 'is not caught by a plain rescue (bug in 0.5.4)' do
    expect(DynamicScope::Query::InvalidValue.ancestors).not_to include(StandardError)
  end

  it 'is unclear for an unknown key, a missing config and nil (bugs in 0.5.4)' do
    expect { filter([:unknown, :eq, '1']) }.to raise_error(NoMethodError)
    expect { Document.dynamic_scope(filters([:size, :eq, '1'])) }.to raise_error(NoMethodError)
    expect { Document.dynamic_scope(nil, FilterHelpers::CONFIG) }.to raise_error(NoMethodError)
  end

  it 'raises Date::Error for an invalid date (bug in 0.5.4)' do
    expect { filter([:signed_on, :eq, '2026-13-45']) }.to raise_error(Date::Error)
    expect { filter([:due_at, :eq, 'soon']) }.to raise_error(Date::Error)
  end
end
