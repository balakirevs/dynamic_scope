# frozen_string_literal: true

class Group < ActiveRecord::Base
end

class Company < ActiveRecord::Base
  belongs_to :group

  scope :zip_search, ->(operator, value) { where(arel_table[:zip].public_send(operator, value)) }
end

class Person < ActiveRecord::Base
end

class Event < ActiveRecord::Base
end

class Comment < ActiveRecord::Base
end

class Document < ActiveRecord::Base
  belongs_to :company
  belongs_to :person
  has_many :events
  has_many :comments

  scope :with_event, ->(_operator, label) { joins(:events).where(events: { label: label }) }
  scope :commented_by, ->(_operator, author) { joins(:comments).where(comments: { author: author }) }
  scope :including_event, ->(_operator, label) { includes(:events).where(events: { label: label }) }
  scope :without_events, ->(_operator, _value) { left_outer_joins(:events).where(events: { id: nil }) }
  scope :event_count, ->(_operator, count) { joins(:events).group(:id).having('COUNT(events.id) >= ?', count) }
  scope :busy, lambda { |_operator, count|
    select('documents.*, COUNT(events.id) AS event_total').joins(:events).group(:id).having('event_total >= ?', count)
  }
  scope :busiest, lambda { |_operator, count|
    joins(:events).group(:id).order(Arel.sql('COUNT(events.id) DESC')).limit(count)
  }
  scope :unfiltered, ->(_operator, _value) {}
  scope :size_in, ->(_operator, value) { where(size: value) }
  scope :kind_in, ->(_operator, value) { where(kind: value.split(',')) }
  scope :signed_in_month, lambda { |_operator, value|
    where(signed_on: Date.strptime(value, '%Y-%m').all_month)
  }
end
