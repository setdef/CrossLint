# frozen_string_literal: true

require "json"
require_relative "../../../mistake"
require_relative "../../mistakes"
require_relative "../../spelling"

module CrossLint
  module Core
    module NgNudge
      class Rc
        class Reading
          attr_reader :changes

          def initialize(file)
            @file = file
            @changes = [] #: Array[String]
            @mistakes = Mistakes::List.new
          end

          def note(change)
            @changes << change
            nil
          end

          def converted(key, given, name)
            converted = yield given
            note("convert #{key} #{given.dump} to #{name} #{converted.dump}") unless converted == given
            converted
          end

          def refuse(key, message) = raise(mistake(key, message))

          def add_mistake(key, message)
            @mistakes << mistake(key, message)
            nil
          end

          def attempt(&) = @mistakes.attempt(&)

          def raise_any = @mistakes.raise_any

          def refuse_unknown(given, known, why, within: nil)
            (given.keys - known).each do |key|
              add_mistake([within, key].compact.join("."), "#{Spelling.unknown('key', key, known)}; #{why}, so remove it")
            end
          end

          def object(value, key)
            case value
            when Hash then value
            else refuse(key, "is #{JSON.generate(value)}, and it takes an object in braces")
            end
          end

          def string(value, key, what)
            case value
            when String then value
            else refuse(key, "is #{JSON.generate(value)}, and it takes #{what}")
            end
          end

          private def mistake(key, message) = Mistake.new("#{key}: #{message}", place: Place.new(file: @file))
        end
      end
    end
  end
end
