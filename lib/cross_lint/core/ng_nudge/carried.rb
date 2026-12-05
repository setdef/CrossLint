# frozen_string_literal: true

module CrossLint
  module Core
    module NgNudge
      class Carried < Data.define(:configuration)
        def lines
          configuration = self.configuration
          plugins = configuration.plugins.flat_map { |plugin| plugin.settings.flat_map { |each| setting_lines(each, "the #{plugin.name} plugin") } }
          [*plugins, *policy_lines(configuration.policies), *mode_lines]
        end

        private def policy_lines(policies)
          policies.map do |policy|
            properties = { "enabled" => policy.enabled, "severity" => policy.severity&.to_s }.compact
            ["set policy #{policy.name.dump}", *properties.map { |name, value| "#{name}=#{kdl(value)}" }].join(" ")
          end
        end

        private def mode_lines
          modes = { "warnings" => configuration.warnings, "verbosity" => configuration.verbosity }
          modes.filter_map { |name, mode| "set #{name} #{mode.to_s.dump}" if mode }
        end

        private def setting_lines(setting, within)
          name = setting.name
          arguments = setting.arguments
          words = [name, *arguments.map { |each| kdl(each) }, *setting.properties.map { |key, value| "#{key}=#{kdl(value)}" }]
          inside = "#{name} #{kdl(arguments.first)} of #{within}"
          ["set #{words.join(' ')} in #{within}", *setting.children.flat_map { |child| setting_lines(child, inside) }]
        end

        private def kdl(value)
          # The only boolean the configuration gets is #false.
          (value == false) ? "#false" : value.to_s.dump
        end
      end
    end
  end
end
