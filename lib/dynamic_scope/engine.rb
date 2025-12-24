module DynamicScope
  if defined?(::Rails::Engine)
    class Engine < ::Rails::Engine #@private
      isolate_namespace DynamicScope
    end
  end
end
