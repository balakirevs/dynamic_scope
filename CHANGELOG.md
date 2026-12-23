# Changelog

## 1.0.0

The gem now contains only Ruby code. The parameters and the config format are the same as in 0.5.4.

### Removed

- The AngularJS, CoffeeScript and Sass files, the view helpers, the translations and the Rails engine
- The dependencies on sass-rails, coffee-rails and i18n-js
- Support for Ruby 3.2 and Rails 8.0

### Changed

- All errors inherit from `DynamicScope::Error`, a `StandardError`. Before, `rescue => e` missed them.
- An unknown key, a missing config and a malformed filter raise a clear error instead of `NoMethodError`.
- An invalid date raises `InvalidValue` instead of `Date::Error`.
- These cases raise an error now. Before, they found nothing or were ignored:
  - an integer list such as `1,2` with an operator other than `in` and `not_in`
  - a number that is too large for the column
  - a boolean other than `1`, `true`, `0` and `false`
  - `year` or `month` on a date or datetime column without a custom scope

### Fixed

- Filters with different relations or joins can be combined. Before, they raised `ArgumentError`.
- Custom scopes may use left joins and `GROUP BY`, also with their own `select`.
- A relation together with a custom scope keeps its join.
- `%` and `_` are normal characters in text filters, not wildcards.
- `boolean` filters by false. Before, the filter was ignored.
- An enum value may contain a comma.
- A datetime without an offset is in `Time.zone`, not in UTC.
- A plain hash with string keys works, and `nil` means no filters.
- The gem works whether it is loaded before or after ActiveRecord.

## 0.5.4

- First published version, with AngularJS directives. The code stays in the branch `0-5-stable`.
