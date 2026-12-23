# frozen_string_literal: true

# SQLite in memory by default. DATABASE_URL selects another database, for example
# mysql2://root:root@127.0.0.1/dynamic_scope_test
ActiveRecord::Base.establish_connection(ENV.fetch('DATABASE_URL', 'sqlite3::memory:'))
ActiveRecord::Schema.verbose = false

ActiveRecord::Schema.define do
  create_table :groups, force: true do |t|
    t.string :name
  end

  create_table :companies, force: true do |t|
    t.string :name
    t.string :zip
    t.references :group
  end

  create_table :people, force: true do |t|
    t.string :name
  end

  create_table :documents, force: true do |t|
    t.string :name
    t.string :note
    t.string :kind
    t.integer :size
    t.boolean :important
    t.date :signed_on
    t.datetime :due_at
    t.integer :fiscal_year
    t.string :period
    t.references :company
    t.references :person
  end

  create_table :events, force: true do |t|
    t.string :label
    t.references :document
  end

  create_table :comments, force: true do |t|
    t.string :author
    t.references :document
  end
end
