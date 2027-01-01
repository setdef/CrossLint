# frozen_string_literal: true

require "test_helper"
require "kdl_schema_contract"

module CrossLint
  # docs/reference/config-kdl.schema.kdl, the schema of config.kdl, held to
  # what CrossLint's reader of the file takes and to
  # docs/reference/configuration.md, so that the three describe one file.
  class ConfigKDLSchemaTest < Minitest::Test
    include KdlSchemaContract::Tests

    SCHEMA = File.join(ROOT, "docs/reference/config-kdl.schema.kdl")

    REFERENCE = File.join(ROOT, "docs/reference/configuration.md")

    # The heading of the reference's section about each top-level node.
    SECTIONS = {
      "crosslint" => "`crosslint`",
      "plugin" => "`plugin`",
      "policy" => "`policy`",
      "warnings" => "`warnings` and `verbosity`",
      "verbosity" => "`warnings` and `verbosity`",
    }.freeze

    Known = KdlSchemaContract::Known

    # Every kind of document the schema and the reader may differ on.
    KNOWN = [
      Known.new("a policy has enabled= or severity=, a rule between two properties", /changes nothing; give it enabled=#false or severity=/),
    ].freeze

    def refusal(text)
      Adapters::KDLConfiguration::Reader.new(Adapters::KDLDocument.new(text, Adapters::KDLConfiguration::FILE)).configuration
      nil
    rescue Core::Mistake => e
      e.message
    end
  end
end
