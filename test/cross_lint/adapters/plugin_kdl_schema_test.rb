# frozen_string_literal: true

require "test_helper"
require "kdl_schema_contract"

module CrossLint
  # docs/reference/plugin-kdl.schema.kdl, the schema of plugin.kdl, held to
  # what CrossLint's reader of the file takes and to docs/reference/plugin.md,
  # so that the three describe one file.
  class PluginKDLSchemaTest < Minitest::Test
    include KdlSchemaContract::Tests

    SCHEMA = File.join(ROOT, "docs/reference/plugin-kdl.schema.kdl")

    REFERENCE = File.join(ROOT, "docs/reference/plugin.md")

    # The heading of the reference's section about each top-level node.
    SECTIONS = {
      "crosslint" => "`crosslint`",
      "artifact" => "`artifact`",
      "artifacts" => "Artifacts a helper declares",
      "policy" => "`policy`",
      "rule" => "Helpers",
      "helper" => "Helpers",
      "setting" => "Steps, settings, and commands",
      "step" => "Steps, settings, and commands",
      "command" => "Steps, settings, and commands",
    }.freeze

    Known = KdlSchemaContract::Known

    # Every kind of document the schema and the reader may differ on.
    KNOWN = [
      Known.new("when's first value is a condition, and a second value follows only piece-exists; one value node checks every value alike",
        /unknown condition|has 1 argument; write it as (?:all|any|not) \{/),
      Known.new("not holds one condition, and KDL Schema counts each name of node apart", /has \d+ conditions; write it as not/),
      Known.new("a regex= is one Ruby reads, with none of what PCRE or JavaScript reads another way, which no pattern can state",
        /regex ".*" (?:has (?!unknown placeholder)|isn't one Ruby reads)|regex captures \(\?</),
      Known.new("a placeholder is one the primary pattern has or its regex captures, a rule between nodes",
        /has unknown placeholder|which neither the primary pattern .* has nor its regex captures/),
      Known.new("a piece's second value is a path pattern, and one value node checks every value alike", /path pattern ".*" (?:has \\|has a [{}] that pairs|is empty)/),
      Known.new("a policy with a block has a rule, and one without takes none, which KDL Schema can't tell apart", /has no rule/),
      Known.new("each helper's name is unique, a rule between nodes", /is declared twice/),
      Known.new("a helper has command= or a command node, one of them, a rule between a property and a node", /has no command=|has both command=/),
      Known.new("(crosslint) goes only on \"ruby\", a rule between a value and its annotation", /names a runtime CrossLint runs on/),
    ].freeze

    def refusal(text)
      manifests = Adapters::KDLPluginManifests
      document = Adapters::KDLDocument.new(text, manifests::FILE, typed: manifests::TYPED)
      manifests::Reader.new(document).manifest
      nil
    rescue Core::Mistake => e
      e.message
    end
  end
end
