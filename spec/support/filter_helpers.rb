module FilterHelpers
  CONFIG = {
    name: { type: :string },
    note: { type: :string, null: true },
    note_without_null: { type: :string, attribute_name: :note },
    kind: { type: :enum, values: ['bill', 'offer', 'terms, signed'] },
    kind_in: { type: :enum, values: %w[bill offer], scope: true },
    size: { type: :integer },
    size_in: { type: :integer, scope: true },
    doubled_size: { type: :integer, attribute_name: :size, value: ->(value) { value.to_i * 2 } },
    important: { type: :boolean },
    signed_on: { type: :date },
    expires_on: { type: :date_future, attribute_name: :signed_on },
    due_at: { type: :datetime },
    fiscal_year: { type: :year },
    period: { type: :month },
    signed_year: { type: :year, attribute_name: :signed_on },
    signed_month: { type: :month, attribute_name: :signed_on },
    due_month: { type: :month, attribute_name: :due_at },
    signed_month_scope: { type: :month, scope: :signed_in_month },
    company_name: { type: :string, relation: :company, attribute_name: :name },
    group_name: { type: :string, relation: { company: :group }, attribute_name: :name },
    person_name: { type: :string, relation: :person, attribute_name: :name },
    company_zip: { type: :string, relation: :company, scope: :zip_search },
    with_event: { type: :string, scope: true },
    commented_by: { type: :string, scope: true },
    including_event: { type: :string, scope: true },
    without_events: { type: :string, scope: true },
    event_count: { type: :integer, scope: true },
    unfiltered: { type: :string, scope: true },
    price: { type: :money }
  }.freeze

  # filters([:size, :eq, '1'], [:name, :matches, 'a']) builds the parameters of a request.
  def filters(*list)
    list.each_with_index.to_h do |(key, operator, value), index|
      [index.to_s, { 'key' => key.to_s, 'operator' => operator.to_s, 'value' => value }.with_indifferent_access]
    end
  end

  def filter(*list, from: Document.all)
    from.dynamic_scope(filters(*list), CONFIG)
  end

  # Table and column names without the quotes that differ between databases.
  def sql(relation)
    relation.to_sql.delete('"`')
  end
end
