module DynamicScope::QueryHelpers
  TRUTHY_VALUES = ['1', 'true', true]

  def query_param_truthy?(value)
    TRUTHY_VALUES.include?(value)
  end
end
