# frozen_string_literal: true

require 'spec_helper'

RSpec.describe 'filter types' do
  describe 'string' do
    let!(:contract) { Document.create!(name: 'Contract') }
    let!(:tract) { Document.create!(name: 'Tract house') }

    before { Document.create!(name: nil) }

    it 'supports every string operator' do
      expect(filter([:name, :eq, 'Contract'])).to contain_exactly(contract)
      expect(filter([:name, :not_eq, 'Contract'])).to contain_exactly(tract)
      expect(filter([:name, :matches, 'tract'])).to contain_exactly(contract, tract)
      expect(filter([:name, :does_not_match, 'house'])).to contain_exactly(contract)
      expect(filter([:name, :begins_with, 'Con'])).to contain_exactly(contract)
      expect(filter([:name, :ends_with, 'house'])).to contain_exactly(tract)
    end

    it 'treats %, _ and \\ as normal characters' do
      discount = Document.create!(name: '100% off')
      path = Document.create!(name: 'a_b\\c')

      expect(filter([:name, :matches, '%'])).to contain_exactly(discount)
      expect(filter([:name, :matches, '_'])).to contain_exactly(path)
      expect(filter([:name, :matches, '\\'])).to contain_exactly(path)
      expect(filter([:name, :begins_with, '100%'])).to contain_exactly(discount)
      expect(filter([:name, :ends_with, '_b\\c'])).to contain_exactly(path)
      expect(filter([:name, :does_not_match, '%'])).to contain_exactly(contract, tract, path)
    end
  end

  describe 'integer' do
    let!(:small) { Document.create!(size: 1) }
    let!(:medium) { Document.create!(size: 2) }
    let!(:large) { Document.create!(size: 3) }

    it 'supports every integer operator' do
      expect(filter([:size, :eq, '2'])).to contain_exactly(medium)
      expect(filter([:size, :not_eq, '2'])).to contain_exactly(small, large)
      expect(filter([:size, :gteq, '2'])).to contain_exactly(medium, large)
      expect(filter([:size, :lteq, '2'])).to contain_exactly(small, medium)
      expect(filter([:size, :in, '1,3'])).to contain_exactly(small, large)
      expect(filter([:size, :in, '1'])).to contain_exactly(small)
      expect(filter([:size, :not_in, '1,3'])).to contain_exactly(medium)
    end

    it 'reads text as 0' do
      expect(filter([:size, :eq, 'SCx1'])).to be_empty
    end

    it 'accepts a number' do
      expect(filter([:size, :eq, 1])).to contain_exactly(small)
    end

    it 'rejects a number that is too large for the column' do
      too_large = '99999999999999999999'

      %i[eq not_eq gteq lteq in not_in].each do |operator|
        expect do
          filter([:size, operator, too_large])
        end.to raise_error(DynamicScope::Query::InvalidValue, /#{too_large}/)
      end
      expect { filter([:size, :in, "1,#{too_large}"]) }.to raise_error(DynamicScope::Query::InvalidValue)
      expect { filter([:fiscal_year, :eq, too_large]) }.to raise_error(DynamicScope::Query::InvalidValue)
    end

    it 'accepts a list only for in and not_in' do
      expect(filter([:size_in, :in, '1,3'])).to contain_exactly(small, large)

      %i[eq not_eq gteq lteq].product(%i[size size_in]).each do |operator, key|
        expect { filter([key, operator, '1,2']) }.to raise_error(DynamicScope::Query::InvalidValue, /1,2/)
      end
    end
  end

  describe 'enum' do
    let!(:bill) { Document.create!(kind: 'bill') }
    let!(:offer) { Document.create!(kind: 'offer') }
    let!(:terms) { Document.create!(kind: 'terms, signed') }

    it 'supports every enum operator' do
      expect(filter([:kind, :eq, 'bill'])).to contain_exactly(bill)
      expect(filter([:kind, :not_eq, 'bill'])).to contain_exactly(offer, terms)
      expect(filter([:kind, :in, 'bill,offer'])).to contain_exactly(bill, offer)
      expect(filter([:kind, :not_in, 'bill,offer'])).to contain_exactly(terms)
    end

    it 'hands a list to a custom scope for every operator' do
      expect(filter([:kind_in, :eq, 'bill,offer'])).to contain_exactly(bill, offer)
    end

    it 'accepts a value that contains a comma, escaped with a backslash in a list' do
      expect(filter([:kind, :eq, 'terms, signed'])).to contain_exactly(terms)
      expect(filter([:kind, :in, 'terms, signed'])).to contain_exactly(terms)
      expect(filter([:kind, :in, 'bill,terms\, signed'])).to contain_exactly(bill, terms)
    end
  end

  describe 'boolean' do
    let!(:important) { Document.create!(important: true) }
    let!(:unimportant) { Document.create!(important: false) }

    it 'finds true values' do
      ['1', 'true', true].each do |value|
        expect(filter([:important, :eq, value])).to contain_exactly(important)
        expect(filter([:important, :not_eq, value])).to contain_exactly(unimportant)
      end
    end

    it 'finds false values' do
      ['0', 'false', false].each do |value|
        expect(filter([:important, :eq, value])).to contain_exactly(unimportant)
        expect(filter([:important, :not_eq, value])).to contain_exactly(important)
      end
    end

    it 'rejects other values' do
      expect { filter([:important, :eq, 'maybe']) }.to raise_error(DynamicScope::Query::InvalidValue, /maybe/)
    end
  end

  describe 'date and date_future' do
    let!(:april) { Document.create!(signed_on: '2026-04-30') }
    let!(:may) { Document.create!(signed_on: '2026-05-31') }

    it 'supports every date operator' do
      %i[signed_on expires_on].each do |key|
        expect(filter([key, :eq, '2026-05-31'])).to contain_exactly(may)
        expect(filter([key, :gteq, '2026-05-01'])).to contain_exactly(may)
        expect(filter([key, :lteq, '2026-05-01'])).to contain_exactly(april)
      end
    end
  end

  describe 'datetime' do
    let!(:morning) { Document.create!(due_at: '2026-05-10 09:00:00 UTC') }
    let!(:evening) { Document.create!(due_at: '2026-05-10 18:00:00 UTC') }

    it 'supports every datetime operator' do
      expect(filter([:due_at, :eq, '2026-05-10T09:00:00Z'])).to contain_exactly(morning)
      expect(filter([:due_at, :gteq, '2026-05-10T10:00:00Z'])).to contain_exactly(evening)
      expect(filter([:due_at, :lteq, '2026-05-10T10:00:00Z'])).to contain_exactly(morning)
    end

    it 'respects the offset of the value' do
      expect(filter([:due_at, :eq, '2026-05-10T11:00:00+02:00'])).to contain_exactly(morning)
    end

    it 'reads a value without an offset in Time.zone' do
      Time.use_zone('Bern') do
        expect(filter([:due_at, :eq, '2026-05-10T11:00'])).to contain_exactly(morning)
        expect(filter([:due_at, :eq, '2026-05-10T09:00:00Z'])).to contain_exactly(morning)
      end
    end

    it 'reads a value without an offset as UTC when Time.zone is not set' do
      Time.use_zone(nil) do
        expect(filter([:due_at, :eq, '2026-05-10T09:00'])).to contain_exactly(morning)
      end
    end
  end

  describe 'year and month' do
    let!(:april) { Document.create!(fiscal_year: 2025, period: '2026-04', signed_on: '2026-04-30') }
    let!(:may) { Document.create!(fiscal_year: 2026, period: '2026-05', signed_on: '2026-05-31') }

    it 'compares a year with an integer column' do
      expect(filter([:fiscal_year, :eq, '2026'])).to contain_exactly(may)
      expect(filter([:fiscal_year, :lteq, '2025'])).to contain_exactly(april)
    end

    it 'compares a month with a string column' do
      expect(filter([:period, :eq, '2026-05'])).to contain_exactly(may)
      expect(filter([:period, :lteq, '2026-04'])).to contain_exactly(april)
    end

    it 'hands the text and every operator to a custom scope' do
      %i[eq gteq lteq eq_since gteq_since lteq_since].each do |operator|
        expect(filter([:signed_month_scope, operator, '2026-05'])).to contain_exactly(may)
      end
    end

    it 'needs a custom scope for a date or datetime column' do
      [[:signed_month, '2026-05'], [:due_month, '2026-05'], [:signed_year, '2026']].each do |key, value|
        expect { filter([key, :eq, value]) }.to raise_error(DynamicScope::Query::UnsupportedType, /custom scope/)
      end
      expect { filter([:signed_month, :eq_since, '2026-05']) }.to raise_error(DynamicScope::Query::UnsupportedType)
    end

    it 'needs a custom scope for the _since operators' do
      %i[eq_since gteq_since lteq_since].each do |operator|
        expect { filter([:period, operator, '2026-05']) }
          .to raise_error(DynamicScope::Query::UnallowedOperator, /custom scope/)
      end
    end
  end
end
