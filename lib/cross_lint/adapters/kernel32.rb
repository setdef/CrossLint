# frozen_string_literal: true

module CrossLint
  module Adapters
    # Only Windows has kernel32.dll, so the coverage of macOS and Linux
    # leaves this file out (test/test_helper.rb), and holds nothing else
    # to it.
    class Kernel32
      def initialize
        # Ruby 4.1 has fiddle as a bundled gem, which the Gemfile asks for
        # on Windows.
        require "fiddle"
        @library = Fiddle.dlopen("kernel32")
      end

      def call(name, arguments, result, *values)
        types = { pointer: Fiddle::TYPE_VOIDP, int: Fiddle::TYPE_INT }
        Fiddle::Function.new(@library[name], arguments.map { |type| types.fetch(type) }, types.fetch(result)).call(*values)
      end

      def last_error = Fiddle.win32_last_error.to_i
    end
  end
end
