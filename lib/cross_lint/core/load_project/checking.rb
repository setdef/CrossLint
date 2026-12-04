# frozen_string_literal: true

require_relative "../mistake"

module CrossLint
  module Core
    class LoadProject
      module Checking
        private def fail_at(declared, message) = raise(Mistake.new(message, place: declared.place))

        private def once(declarations, kind)
          declarations.each_with_index do |declaration, index|
            name = declaration.name
            first = declarations.take(index).find { |other| other.name == name }
            fail_at(declaration, "#{kind} #{name.dump} is declared twice; the first is on line #{first.place.line}") if first
          end
        end
      end
    end
  end
end
