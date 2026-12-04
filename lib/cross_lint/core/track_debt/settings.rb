# frozen_string_literal: true

require_relative "../mistake"
require_relative "../spelling"

module CrossLint
  module Core
    class TrackDebt
      class Report < Data.define(:commented, :matching)
        SEVERITIES = %w[error warning none].freeze

        PROPERTIES = %w[commented matching].freeze

        def self.read(setting)
          refuse = -> (message) { raise Mistake.new(message, place: setting.place) }
          properties = setting.properties
          refuse.call("report-entries takes no arguments, only commented= and matching=") unless setting.arguments.empty?
          unknown = properties.keys - PROPERTIES
          refuse.call("#{Spelling.unknown('property', unknown.fetch(0), PROPERTIES)} for report-entries") unless unknown.empty?
          commented = properties["commented"]
          refuse.call("commented= takes #{Spelling.list(SEVERITIES.map(&:dump))}, not #{commented.inspect}") unless [nil, *SEVERITIES].include?(commented)
          matching = properties["matching"]
          refuse.call("matching= takes a regular expression, as a string") unless matching.nil? || matching.is_a?(String)
          new(commented: commented&.to_sym, matching: matching && Regexp.new(matching))
        rescue RegexpError => error
          raise Mistake.new("matching= isn't a regular expression CrossLint reads: #{error}", place: setting.place)
        end

        def severity(comment, otherwise)
          counts = !comment.empty? && (matching.nil? || matching.match?(comment))
          counts ? (commented || otherwise) : otherwise
        end
      end

      class Settings < Data.define(:file, :report)
        def self.read(settings)
          found = {} #: Hash[String, Setting]
          settings.each do |setting|
            refuse = -> (message) { raise Mistake.new(message, place: setting.place) }
            first = found[setting.name]
            refuse.call("#{setting.name} is set twice; the first is on line #{first.place.line}") if first
            refuse.call("#{setting.name} takes no settings inside it") unless setting.children.empty?
            found[setting.name] = setting
          end
          new(file: found["file"]&.then { |setting| file(setting) } || FILE, report: found["report-entries"]&.then { |setting| Report.read(setting) })
        end

        def self.file(setting)
          refuse = -> (message) { raise Mistake.new(message, place: setting.place) }
          arguments = setting.arguments
          path = arguments.first
          unless arguments.size == 1 && path.is_a?(String) && setting.properties.empty?
            refuse.call("file takes one path and nothing else, as in file #{FILE.dump}")
          end
          return path unless path.empty? || path.match?(%r{\A(?:[/\\]|[A-Za-z]:)}) || path.split(%r{[/\\]}).include?("..")

          refuse.call("file takes a path relative to the project's root, not #{path.dump}")
        end
        private_class_method :file
      end
    end
  end
end
