# dynamic_scope

dynamic_scope turns the filter parameters of a request into an ActiveRecord query. You describe
in a config which filters a user may use. The gem checks every filter against this config and
returns a relation, which you can order, paginate and combine as usual.

It needs Ruby 3.3 or newer and Rails (ActiveRecord) 8.1. It has no JavaScript and no view helpers.

```ruby
gem 'dynamic_scope', '~> 1.0'
```

**For AngularJS, stay on `~> 0.5`.**

## Example

The models:

```ruby
class Document < ApplicationRecord
  belongs_to :company

  scope :signed_in, ->(operator, value) do
    month = Date.strptime(value, '%Y-%m')

    case operator
    when :eq then where(signed_on: month.all_month)
    when :gteq then where(signed_on: month..)
    when :lteq then where(signed_on: ..month.end_of_month)
    end
  rescue Date::Error
    raise DynamicScope::Query::InvalidValue, "Invalid month: #{value}"
  end
end
```

The controller, with the config:

```ruby
class DocumentsController < ApplicationController
  FILTERS = {
    name: { type: :string },
    kind: { type: :enum, values: %w[bill offer] },
    company_name: { type: :string, relation: :company, attribute_name: :name },
    signed_in: { type: :month, scope: true }
  }.freeze

  rescue_from DynamicScope::Error do |error|
    render plain: error.message, status: :bad_request
  end

  def index
    @documents = Document.dynamic_scope(params[:filters], FILTERS).order(:name)
  end
end
```

A plain HTML form. Each filter has a number of its own:

```html
<form action="/documents" method="get">
  <input type="hidden" name="filters[0][key]" value="name">
  <select name="filters[0][operator]" aria-label="Name">
    <option value="matches">contains</option>
    <option value="begins_with">begins with</option>
  </select>
  <input type="text" name="filters[0][value]" aria-label="Text">

  <input type="hidden" name="filters[1][key]" value="company_name">
  <input type="hidden" name="filters[1][operator]" value="eq">
  <label>Company <input type="text" name="filters[1][value]"></label>

  <button>Search</button>
</form>
```

The form sends these parameters:

```ruby
{
  '0' => { 'key' => 'name', 'operator' => 'matches', 'value' => 'rent' },
  '1' => { 'key' => 'company_name', 'operator' => 'eq', 'value' => 'Acme' }
}
```

The relation finds the documents of Acme with "rent" in their name.

## Parameters

A record must match all filters. Without parameters, the relation finds every record.

- `key`, `operator` and `value` are required. A filter with an empty value is ignored.
- `null: '1'` also finds records without a value when the operator is negative (`not_eq`,
  `does_not_match`, `not_in`). `null: '0'` switches this off when the config switches it on.

## Types and operators

| Type | Operators | Value |
| --- | --- | --- |
| `string` | `eq`, `not_eq`, `matches`, `does_not_match`, `begins_with`, `ends_with` | Text. `%` and `_` are normal characters. |
| `integer` | `eq`, `not_eq`, `gteq`, `lteq`, `in`, `not_in` | A number, or a list such as `1,2` for `in` and `not_in`. Text counts as the number at its start, or 0: `10 000` is 10. |
| `enum` | `eq`, `not_eq`, `in`, `not_in` | One of `values`, or a list such as `bill,offer` for `in` and `not_in`. In a list, write a comma inside a value as `\,`. |
| `boolean` | `eq`, `not_eq` | `1`, `true`, `0` or `false` |
| `date`, `date_future` | `eq`, `gteq`, `lteq` | A date such as `2026-05-31`. Both types filter in the same way. |
| `datetime` | `eq`, `gteq`, `lteq` | A date with a time. Without an offset, the time is in `Time.zone`, or in UTC when no zone is set. |
| `year` | `eq`, `gteq`, `lteq` | A year such as `2026` |
| `month` | `eq`, `gteq`, `lteq`, `eq_since`, `gteq_since`, `lteq_since` | A month such as `2026-05` |

`gteq` means "at least" and `lteq` means "at most".

`year` and `month` have limits. **The gem does not check their values**, so `abc` reaches the column or
your custom scope as it is. It compares the value with the column as it is, so a year works
for an integer column and a month for a string column. For a date or datetime column, and for the
three `_since` operators, you need a custom scope. Without one, the gem raises an error.

## Config

| Key | Meaning |
| --- | --- |
| `type` | Required. One of the types above. |
| `values` | The allowed values of an `enum`. |
| `attribute_name` | The column, if it differs from the key. |
| `relation` | The association that has the column, for example `:company` or `{ company: :group }`. |
| `scope` | `true` or a name: use a custom scope instead of a column. |
| `null` | `true`: negative operators also find records without a value. |
| `value` | A lambda that changes the value first, for example `->(value) { value.delete('-') }`. |

The gem ignores other keys, so you can keep data for your own form there.

A model can have a default config. Then you call `dynamic_scope` with the parameters only:

```ruby
Document.dynamic_scope_config = { name: { type: :string } }
Document.dynamic_scope(params[:filters])
```

## Custom scopes

With `scope: true`, the filter calls the scope with the same name as the key. `scope: :other_name`
calls another one. The scope receives the operator as a symbol and the value, and returns a relation.
If it returns `nil`, the filter is ignored.

- An `enum` arrives as text, also when it is a list. An `integer` list arrives as an array.
- `year` and `month` arrive as text that the gem has **not** checked. The scope must handle values such
  as `abc` itself. Raise `DynamicScope::Query::InvalidValue`, as in the example, so that `rescue_from`
  catches it.
- Values of the other types are checked before the scope is called.
- With `relation`, the gem calls the scope of the related model.

The scope may use joins, includes and `GROUP BY`. A scope with `GROUP BY` runs as a subquery:

- If it has its own `select`, the primary key must be part of it, for example
  `select('documents.*, COUNT(events.id) AS total')`. The extra columns are not in the result.
- It counts all rows that match the relation you start from. Other filters do not change the count.
- Its order has no effect. A `limit` or `offset` raises `ArgumentError`, because that is a mistake in the
  code and not in the request.

Filters on the same association share one join. So
two filters on a `has_many` association find only records where one associated row matches both.

## Errors

Every error about a filter inherits from `DynamicScope::Error`, which is a `StandardError`. The classes are in
`DynamicScope::Query`.

| Error | Cause |
| --- | --- |
| `UnknownKey` | The config has no such key. |
| `MissingRequiredKey` | A filter has no `key`, `operator` or `value`. |
| `UnallowedOperator` | The type does not support the operator, or the operator needs a custom scope. |
| `InvalidValue` | The value does not fit the type: an invalid date, an enum value that is not allowed, or a number that is too large for the column. |
| `UnsupportedType` | A mistake in the config: the type does not exist, or it needs a custom scope. |

A user can cause the first four by typing a value or changing the URL. The `rescue_from` in the
example answers with 400 Bad Request instead of a server error.

## Upgrading from 0.5

The parameters and the config format are the same. The Ruby calls do not change.

1. Remove the AngularJS screens that use the gem. Version 1.0 has no JavaScript, Sass, view helpers
   or translations. If your own code needs sass-rails, coffee-rails or i18n-js, add them to your
   Gemfile, because the gem no longer installs them.
2. Add the `rescue_from` from the example. Some input that 0.5 ignored, or that found nothing, now
   raises an error. The [changelog](CHANGELOG.md) lists each case.
3. Check filters where users type `%` or `_` as wildcards. They are normal characters now.
4. Check `datetime` values without an offset. They are now in `Time.zone`, not in UTC.

The code of 0.5 stays in the branch `0-5-stable`.

## Development

```sh
bundle install
bundle exec rake
```

The tests use SQLite in memory. Set `DATABASE_URL` to run them on MariaDB, for both commands:

```sh
export DATABASE_URL=mysql2://root:root@127.0.0.1/dynamic_scope_test
```

## License

[MIT](LICENSE.txt)
