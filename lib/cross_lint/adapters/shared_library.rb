# frozen_string_literal: true

module CrossLint
  module Adapters
    class SharedLibrary
      def initialize(name, error)
        # Ruby 4.1 has fiddle as a bundled gem, which the Gemfile asks for:
        # for the app on Windows, the one system whose app uses it, and for
        # the tests elsewhere.
        require "fiddle"
        @library = Fiddle.dlopen(name)
        @error = error
        @types = { pointer: Fiddle::TYPE_VOIDP, int: Fiddle::TYPE_INT }
      end

      def call(name, arguments, result, *values)
        Fiddle::Function.new(@library[name], arguments.map { |type| @types.fetch(type) }, @types.fetch(result)).call(*values)
      end

      def last_error = Fiddle.public_send(@error).to_i
    end
  end
end
