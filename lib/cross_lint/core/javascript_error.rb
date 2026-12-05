# frozen_string_literal: true

module CrossLint
  module Core
    class JavaScriptError < StandardError; end

    class InvalidExpression < JavaScriptError; end
  end
end
