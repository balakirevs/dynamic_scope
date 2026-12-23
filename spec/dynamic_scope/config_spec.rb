require 'spec_helper'

RSpec.describe 'config and parameters' do
  let!(:noted) { Document.create!(name: 'Noted', note: 'paid', size: 4) }
  let!(:other) { Document.create!(name: 'Other', note: 'open', size: 2) }
  let!(:blank) { Document.create!(name: 'Blank', note: nil, size: nil) }

  it 'finds everything without filters' do
    expect(Document.dynamic_scope({}, FilterHelpers::CONFIG)).to contain_exactly(noted, other, blank)
  end

  it 'ignores a filter without a value' do
    [nil, '', '  '].each do |value|
      expect(filter([:name, :eq, value])).to contain_exactly(noted, other, blank)
    end
  end

  it 'accepts symbols and Rails parameters' do
    symbols = { '0' => { key: :size, operator: :eq, value: '4' } }

    expect(Document.dynamic_scope(symbols, FilterHelpers::CONFIG)).to contain_exactly(noted)
    expect(filter([:size, :eq, '4'])).to contain_exactly(noted)
  end

  it 'does not find string keys of a plain hash (bug in 0.5.4)' do
    strings = { '0' => { 'key' => 'size', 'operator' => 'eq', 'value' => '4' } }

    expect { Document.dynamic_scope(strings, FilterHelpers::CONFIG) }.to raise_error(NoMethodError)
  end

  it 'includes NULL in a negative filter when the config says so' do
    expect(filter([:note, :not_eq, 'paid'])).to contain_exactly(other, blank)
    expect(filter([:note, :does_not_match, 'pai'])).to contain_exactly(other, blank)
    expect(filter([:note, :eq, 'paid'])).to contain_exactly(noted)
    expect(filter([:note_without_null, :not_eq, 'paid'])).to contain_exactly(other)
  end

  it 'lets the parameters decide about NULL' do
    with_null = filters([:note_without_null, :not_eq, 'paid'])
    with_null['0']['null'] = '1'
    without_null = filters([:note, :not_eq, 'paid'])
    without_null['0']['null'] = '0'

    expect(Document.dynamic_scope(with_null, FilterHelpers::CONFIG)).to contain_exactly(other, blank)
    expect(Document.dynamic_scope(without_null, FilterHelpers::CONFIG)).to contain_exactly(other)
  end

  it 'changes the value with a lambda' do
    expect(filter([:doubled_size, :eq, '2'])).to contain_exactly(noted)
  end

  it 'ignores config keys that it does not know' do
    config = { size: { type: :integer, operators: [:eq], section: :numbers } }

    expect(Document.dynamic_scope(filters([:size, :gteq, '3']), config)).to contain_exactly(noted)
  end

  describe 'dynamic_scope_config' do
    after { Document.dynamic_scope_config = nil }

    it 'is the default config of the model' do
      Document.dynamic_scope_config = { size: { type: :integer } }

      expect(Document.dynamic_scope(filters([:size, :eq, '2']))).to contain_exactly(other)
    end
  end
end
