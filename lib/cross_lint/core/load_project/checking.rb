# frozen_string_literal: true

require_relative "../../mistake"

module CrossLint
  module Core
    class LoadProject
      module Checking
        private def fail_at(declared, message) = raise(Mistake.new(message, place: declared.place))

        private def once(declarations)
          declarations.each_with_index do |declaration, index|
            name = declaration.name
            raise Mistake.twice("is declared", again: declaration) if declarations.take(index).any? { |other| other.name == name }
          end
        end
      end
    end
  end
end
