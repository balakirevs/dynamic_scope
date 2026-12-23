require 'spec_helper'

RSpec.describe 'combined filters' do
  let(:group) { Group.create!(name: 'Holding') }
  let(:acme) { Company.create!(name: 'Acme', zip: '1000', group: group) }
  let(:beta) { Company.create!(name: 'Beta', zip: '2000') }
  let(:paul) { Person.create!(name: 'Paul') }

  let!(:first) { Document.create!(name: 'first', size: 1, company: acme, person: paul) }
  let!(:second) { Document.create!(name: 'second', size: 2, company: beta, person: paul) }
  let!(:third) { Document.create!(name: 'third', size: 3, company: acme) }

  before do
    first.events.create!([{ label: 'sent' }, { label: 'signed' }])
    third.events.create!(label: 'sent')
  end

  it 'joins all filters with AND, also on the same column' do
    expect(filter([:size, :gteq, '2'], [:size, :lteq, '2'])).to contain_exactly(second)
    expect(filter([:size, :eq, '1'], [:size, :eq, '2'])).to be_empty
  end

  it 'filters by a relation and by a nested relation' do
    expect(filter([:company_name, :eq, 'Acme'])).to contain_exactly(first, third)
    expect(filter([:group_name, :eq, 'Holding'])).to contain_exactly(first, third)
  end

  it 'combines a relation with a plain filter in both orders' do
    expect(filter([:company_name, :eq, 'Acme'], [:size, :eq, '1'])).to contain_exactly(first)
    expect(filter([:size, :eq, '1'], [:company_name, :eq, 'Acme'])).to contain_exactly(first)
  end

  it 'cannot combine two relations (bug in 0.5.4)' do
    expect { filter([:company_name, :eq, 'Acme'], [:person_name, :eq, 'Paul']) }.to raise_error(ArgumentError)
  end

  describe 'custom scopes' do
    it 'uses a scope with joins or includes, without duplicates' do
      expect(filter([:with_event, :eq, 'sent'])).to contain_exactly(first, third)
      expect(filter([:including_event, :eq, 'sent'], [:size, :eq, '3'])).to contain_exactly(third)
    end

    it 'does not filter when the scope returns nil' do
      expect(filter([:unfiltered, :eq, 'x'])).to contain_exactly(first, second, third)
    end

    it 'cannot use a scope with a left join or a group (bug in 0.5.4)' do
      expect { filter([:without_events, :eq, 'yes']) }.to raise_error(ArgumentError)
      expect { filter([:event_count, :gteq, '2']) }.to raise_error(ArgumentError)
    end

    it 'loses the join of a relation with a custom scope (bug in 0.5.4)' do
      expect { filter([:company_zip, :eq, '1000']).to_a }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  describe 'the relation it starts from' do
    it 'keeps conditions, joins, order and limit' do
      from = Document.joins(:company).where(companies: { name: 'Acme' }).order(size: :desc).limit(1)

      expect(filter([:size, :lteq, '3'], from: from)).to eq([third])
      expect(filter([:with_event, :eq, 'signed'], from: from)).to eq([first])
    end

    it 'keeps the joins of the filters visible to the caller' do
      expect(filter([:company_name, :eq, 'Acme']).joins_values).to eq([:company])
    end
  end
end
