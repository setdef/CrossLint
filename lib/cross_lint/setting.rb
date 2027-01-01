# frozen_string_literal: true

module CrossLint
  class Setting < Data.define(:name, :arguments, :properties, :children, :place); end
end
