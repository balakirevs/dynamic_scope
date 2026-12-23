# frozen_string_literal: true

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

  it 'combines several relations' do
    expect(filter([:company_name, :eq, 'Acme'], [:person_name, :eq, 'Paul'])).to contain_exactly(first)
    expect(filter([:person_name, :eq, 'Paul'], [:with_event, :eq, 'sent'], [:group_name, :eq, 'Holding']))
      .to contain_exactly(first)
  end

  describe 'custom scopes' do
    it 'uses a scope with joins or includes, without duplicates' do
      expect(filter([:with_event, :eq, 'sent'])).to contain_exactly(first, third)
      expect(filter([:including_event, :eq, 'sent'], [:size, :eq, '3'])).to contain_exactly(third)
    end

    it 'does not filter when the scope returns nil' do
      expect(filter([:unfiltered, :eq, 'x'])).to contain_exactly(first, second, third)
    end

    it 'uses a scope with a left join' do
      expect(filter([:without_events, :eq, 'yes'])).to contain_exactly(second)
      expect(filter([:without_events, :eq, 'yes'], [:company_name, :eq, 'Acme'])).to be_empty
    end

    it 'uses a scope with GROUP BY and HAVING' do
      expect(filter([:event_count, :gteq, '2'])).to contain_exactly(first)
      expect(filter([:company_name, :eq, 'Acme'], [:event_count, :gteq, '1'])).to contain_exactly(first, third)
    end

    it 'uses a grouped scope with its own SELECT' do
      expect(filter([:busy, :gteq, '2'])).to contain_exactly(first)
      expect(filter([:company_name, :eq, 'Acme'], [:busy, :gteq, '1'])).to contain_exactly(first, third)
    end

    it 'refuses a grouped scope with a limit of its own' do
      expect { filter([:busiest, :eq, '1']) }.to raise_error(ArgumentError, /busiest.*limit/)
    end

    it 'accepts a grouped scope when only the starting relation has a limit' do
      from = Document.order(size: :desc).limit(1)

      expect(filter([:event_count, :gteq, '1'], from: from)).to eq([third])
      expect(filter([:busy, :gteq, '1'], from: from)).to eq([third])
    end

    it 'does not let other filters change what a GROUP BY counts' do
      third.comments.create!([{ author: 'Ann' }, { author: 'Ann' }])
      first.comments.create!(author: 'Ann')

      expect(filter([:event_count, :gteq, '2'], [:with_event, :eq, 'signed'])).to contain_exactly(first)
      expect(filter([:event_count, :gteq, '2'], [:commented_by, :eq, 'Ann'])).to contain_exactly(first)
    end

    it 'calls the scope on the model of the relation' do
      expect(filter([:company_zip, :eq, '1000'])).to contain_exactly(first, third)
      expect(filter([:company_zip, :eq, '1000'], [:size, :eq, '3'])).to contain_exactly(third)
    end
  end

  describe 'compared with the single filters' do
    let(:list) do
      [
        [:size, :gteq, '2'], [:name, :matches, 'ir'], [:company_name, :eq, 'Acme'], [:person_name, :eq, 'Paul'],
        [:group_name, :eq, 'Holding'], [:company_zip, :eq, '1000'], [:with_event, :eq, 'sent'],
        [:including_event, :eq, 'sent'], [:event_count, :gteq, '2'], [:commented_by, :eq, 'Ann'],
        [:busy, :gteq, '1'],
        [:unfiltered, :eq, 'x']
      ]
    end

    before { [first, first, second, third].each { |document| document.comments.create!(author: 'Ann') } }

    it 'finds the records that every single filter finds, for each pair in both orders' do
      list.permutation(2) do |one, other|
        expect(filter(one, other).to_a).to match_array(filter(one).to_a & filter(other).to_a), "#{one} and #{other}"
      end
    end

    # The filters share one join, so both conditions must hold for the same event.
    it 'finds less for two different conditions on the same has_many relation' do
      expect(filter([:with_event, :eq, 'sent']).to_a & filter([:with_event, :eq, 'signed']).to_a).to eq([first])

      expect(filter([:with_event, :eq, 'sent'], [:with_event, :eq, 'signed'])).to be_empty
      expect(filter([:with_event, :eq, 'sent'], [:including_event, :eq, 'signed'])).to be_empty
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
