# frozen_string_literal: true

require_relative "../mistake"
require_relative "../spelling"

module CrossLint
  module Core
    class TrackDebt
      class Identity < Data.define(:plugin, :policy, :artifact, :role, :detail, :key, :built_in)
        def self.of(violation) = new(plugin: violation.plugin, policy: violation.policy, artifact: violation.artifact,
          role: violation.role, detail: violation.detail.to_s, key: violation.key, built_in: violation.built_in)

        def rule = "#{plugin}/#{policy}"

        # What an entry's Artifact column can hold for it: its name or its
        # key, such as the base path ng-nudge writes, each alone or with
        # its role.
        def artifacts = [artifact, key].compact.flat_map { |name| [name, "#{name}.#{role}"] }
      end

      class Match < Data.define(:entry, :plugin, :policy, :identities)
        def rule = "#{plugin}/#{policy}"

        def paid_off? = identities.empty?

        def coarse
          artifacts = identities.map { |identity| [identity.artifact, identity.role] }.uniq
          if artifacts.size > 1
            "the entry for #{rule} on #{entry.artifact} matches the violations of #{artifacts.size} artifacts, " \
              "#{Spelling.list(artifacts.map { |artifact, role| "#{artifact} as #{role}" }, 'and')}; " \
              "crosslint debt update writes one entry for each"
          elsif !identities.all? { |identity| identity.detail == entry.detail.to_s }
            "the entry for #{rule} on #{entry.artifact} has no detail, so it matches every violation of #{rule} on it; " \
              "crosslint debt update writes one entry for each, with its detail"
          end
        end
      end

      class Matching
        attr_reader :debt, :identities, :pairs

        def initialize(input, debt)
          @input = input
          @debt = debt
          @identities = input.violations.map { |violation| Identity.of(violation) }.uniq
          named = debt.entries.select(&:detail).flat_map { |entry| match(entry, [])&.identities || [] }
          @pairs = debt.entries.map { |entry| [entry, match(entry, named)] } #: Array[[DebtEntry, Match?]]
        end

        def checked = pairs.filter_map(&:last)

        def excused
          identities = checked.flat_map(&:identities)
          @input.violations.select { |violation| identities.include?(Identity.of(violation)) }
        end

        private

        # An entry with no detail matches every detail of a violation a
        # built-in rule reported, which gave none before it did, unless an
        # entry has its detail, as the identities in `named` do; one
        # ng-nudge wrote, with a policy's name alone, matches every detail
        # of any violation.
        def match(entry, named)
          plugin, policy = resolve(entry)
          return unless plugin && policy

          legacy = !entry.rule.include?("/") && entry.detail.nil?
          undetailed = entry.detail.nil?
          matched = identities.select do |identity|
            [identity.plugin, identity.policy] == [plugin, policy] && identity.artifacts.include?(entry.artifact) &&
              (legacy || (undetailed && identity.built_in && !named.include?(identity)) || identity.detail == entry.detail.to_s)
          end
          Match.new(entry:, plugin:, policy:, identities: matched)
        end

        def resolve(entry)
          project = @input.project
          rule = entry.rule
          name, slash, policy = rule.partition("/")
          if slash.empty?
            owners = project.plugins.select { |plugin| plugin.manifest.policies.any? { |each| each.name == rule } }
            if owners.size > 1
              raise Mistake.new("has an entry for #{rule.dump}, a policy of #{Spelling.list(owners.map(&:name), 'and')}; " \
                "write it as PLUGIN/POLICY", place: Place.new(file: debt.file, line: entry.line))
            end
            owner = owners.first
            return unless owner

            name = owner.name
            policy = rule
          end
          listed = project.plugins.any? { |plugin| plugin.name == name }
          [name, policy] if listed && !project.configuration.off?(name, policy) && !@input.faulted.include?(name)
        end
      end
    end
  end
end
