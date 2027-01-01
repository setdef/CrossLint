# frozen_string_literal: true

require_relative "../mistake"

module CrossLint
  module Core
    class Mistakes < Mistake
      attr_reader :all

      def self.of(mistakes) = mistakes.one? ? mistakes.fetch(0) : new(mistakes)

      def initialize(all)
        super("#{all.size} mistakes: " + all.map(&:text).join("; "))
        @all = all
      end

      class List
        def initialize
          @all = [] #: Array[Mistake]
        end

        def <<(mistake)
          @all << mistake
          self
        end

        def concat(mistakes)
          @all.concat(mistakes)
          self
        end

        def attempt
          yield
        rescue Mistake => mistake
          concat(mistake.all)
          nil
        end

        def raise_any
          raise Mistakes.of(@all) unless @all.empty?
        end
      end
    end
  end
end
