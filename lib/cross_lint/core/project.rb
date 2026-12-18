# frozen_string_literal: true

module CrossLint
  module Core
    class Plugin < Data.define(:name, :folder, :listing, :manifest)
      def targets(policy)
        applies_to = policy.applies_to
        unless applies_to
          named = policy.pieces
          return manifest.artifacts.select { |artifact| named.all? { |piece| artifact.piece(piece) } }.map { |artifact| [name, artifact.name] }
        end

        [applies_to.target(name)]
      end

      def targets_of(policies) = policies.flat_map { |policy| targets(policy) }

      def kinds = manifest.artifacts.map { |declaration| [name, declaration.name] }
    end

    class PluginListing < Data.define(:file, :plugins, :unfetched); end

    class Project < Data.define(:root, :configuration, :plugins)
      def plugins_with_policy(name) = plugins.select { |plugin| plugin.manifest.policies.any? { |policy| policy.name == name } }

      def unused_rules
        plugins.flat_map do |plugin|
          used = plugin.manifest.policies.flat_map(&:rules).map(&:name)
          plugin.manifest.rules.reject { |rule| used.include?(rule.name) }.map { |rule| [plugin, rule] }
        end
      end
    end
  end
end
