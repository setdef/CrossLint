# frozen_string_literal: true

require_relative "check_result"

module CrossLint
  module Core
    class FoundArtifacts < Data.define(:kinds, :checked)
      def artifacts(plugin, role) = kinds.fetch(plugin).fetch(role)

      def counts
        names = checked.map(&:last)
        checked.map do |plugin, role|
          [(names.count(role) > 1) ? "#{plugin}/#{role}" : role, artifacts(plugin, role).size] #: [String, Integer]
        end
      end

      def passed(violations)
        failed = violations.map { |violation| [violation.artifact, violation.role] }
        checked.flat_map { |plugin, role| artifacts(plugin, role) }.reject { |artifact| failed.include?([artifact.name, artifact.role]) }
      end

      def unmatched(plugin)
        declarations = plugin.manifest.artifacts
        empty = declarations.select { |declaration| artifacts(plugin.name, declaration.name).empty? }
        # An optional artifact is one a project may well not have, so its
        # pattern is reported only when no artifact of its plugin matches a
        # file, as when a setting names the wrong folder.
        optional = empty.find(&:optional)
        if optional && empty.size == declarations.size
          return [
Notice.new(place: optional.place,
  message: "no file matches the primary pattern of any role of plugin #{plugin.name}, such as #{optional.primary.source.dump}"),
]
        end

        empty.reject(&:optional).map do |declaration|
          found = declaration.regex ? "no file that #{declaration.primary.source.dump} matches has a match of its regex" : "no file matches #{declaration.primary.source.dump}"
          Notice.new(place: declaration.place, message: "#{found}, the primary pattern of role #{declaration.name.dump}")
        end
      end
    end
  end
end
