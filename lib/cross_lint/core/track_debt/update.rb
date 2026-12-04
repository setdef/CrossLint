# frozen_string_literal: true

require_relative "../debt_file"

module CrossLint
  module Core
    class TrackDebt
      class Change < Data.define(:entry, :written, :kind)
        # The entry as it was read, or, when it wasn't read as it is
        # written, rewritten as it now is.
        def self.keep(entry) = new(entry:, written: [entry], kind: entry.source ? :kept : :rewritten)

        def self.replace(entry, written) = new(entry:, written:, kind: :rewritten)

        def self.remove(entry) = new(entry:, written: [], kind: :removed)

        def removed? = kind == :removed

        def rewritten? = kind == :rewritten

        def lines
          case kind
          when :kept then []
          when :removed then ["remove #{entry.description}, line #{entry.line}"]
          else ["replace #{entry.description}, line #{entry.line}"] + written.map { |each| "add #{each.description}" }
          end
        end
      end

      class Update
        attr_reader :changes, :added

        def initialize(matching)
          @debt = matching.debt
          @identities = matching.identities
          covered = [] #: Array[Identity]
          @changes = matching.pairs.map do |entry, match|
            next Change.keep(entry) unless match

            left = match.identities - covered
            covered.concat(left)
            if match.coarse
              Change.replace(entry, entries(left, entry.comment))
            elsif left.empty?
              Change.remove(entry)
            else
              Change.keep(entry)
            end
          end
          @added = entries(@identities - covered, "")
        end

        def written = @debt.with(entries: changes.flat_map(&:written) + added)

        def lines = changes.flat_map(&:lines) + added.map { |entry| "add #{entry.description}" }

        def counts
          rewritten = changes.count(&:rewritten?)
          counts = ["#{added.size} #{(added.size == 1) ? 'entry' : 'entries'} added", "#{changes.count(&:removed?)} removed"]
          counts << "#{rewritten} rewritten" unless rewritten.zero?
          counts.join(", ")
        end

        private

        def entries(identities, comment) = identities.sort_by(&:deconstruct).map { |identity| entry(identity, comment) }

        # An entry is keyed by its artifact, or by its artifact and role
        # when another artifact of the policy has that key.
        def entry(identity, comment)
          roles = @identities.select { |other| [other.plugin, other.policy, other.artifact] == [identity.plugin, identity.policy, identity.artifact] }
            .map(&:role).uniq
          DebtEntry.fresh(rule: identity.rule, artifact: (roles.size > 1) ? "#{identity.artifact}.#{identity.role}" : identity.artifact, comment:,
            detail: (identity.detail unless identity.detail.empty?))
        end
      end
    end
  end
end
