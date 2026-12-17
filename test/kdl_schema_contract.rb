# frozen_string_literal: true

require_relative "kdl_schema"

# SPDX-SnippetBegin
# SPDX-License-Identifier: MIT
# SPDX-SnippetCopyrightText: 2026 setdef
# SPDX-SnippetComment: Ported from Fledge (https://github.com/setdef/Fledge), test/support/fledge_kdl_contract.rb and test/fledge_kdl_schema_test.rb at v0.30.0. The port serves two schemas, each with its reference and its reader; tries the edges of CrossLint's values in place of fledge.kdl's; asks CrossLint's readers in place of Fledge::App; reads a node or a prop with no name; and finds each top-level node's text in the reference by a table of headings.

# What the tests of a schema in docs/reference compare: documents made from
# the examples in the schema's reference and changed one part at a time, as
# the schema defines the parts, and for each whether the schema takes it
# (KdlSchema) and whether CrossLint's reader of the file takes it. And the
# schema held to its reference, so that the three describe one file.
module KdlSchemaContract
  ROOT = File.expand_path("..", __dir__)

  # Writes nodes as KDL 2, every string quoted, and every character KDL
  # could read otherwise than as itself escaped.
  module Text
    ESCAPED = /["\\\x00-\x1f\x7f\u0080-\u00a0\u1680\u2000-\u200f\u2028-\u202f\u205f\u2066-\u2069\u3000\ufeff]/

    def self.document(nodes) = "#{nodes.map { |node| node(node, '') }.join("\n")}\n"

    def self.node(node, indent)
      line = "#{indent}#{annotation(node.type)}#{string(node.name)}"
      line += node.values.map { |value| " #{value(value)}" }.join
      line += node.props.map { |key, value| " #{string(key)}=#{value(value)}" }.join
      return line if node.children.empty?

      "#{line} {\n#{node.children.map { |child| node(child, "#{indent}    ") }.join("\n")}\n#{indent}}"
    end

    def self.value(value) = annotation(value.type) + scalar(value.value)

    def self.annotation(type) = type ? "(#{string(type)})" : ""

    def self.scalar(raw)
      case raw
      when String then string(raw)
      when true then "#true"
      when false then "#false"
      when nil then "#null"
      else raw.to_s
      end
    end

    def self.string(text) = "\"#{text.gsub(ESCAPED) { |char| %w[" \\].include?(char) ? "\\#{char}" : "\\u{#{char.ord.to_s(16)}}" }}\""
  end

  # The examples of each top-level node that the kdl blocks of +reference+
  # give, by the node's name.
  def self.seeds(reference)
    blocks = File.read(reference).scan(/^```kdl\n(.*?)^```$/m).flatten
    blocks.flat_map { |text| KdlSchema.parse(text) }.uniq.group_by(&:name)
  end

  # One document to judge: +label+ says how it was made.
  Case = Data.define(:label, :nodes) do
    def text = Text.document(nodes)
  end

  # The documents: each example of each node alone; and, once for each part
  # the schema defines, on the first example that has it, that example
  # changed in that part: a node given twice, renamed, annotated, or given a
  # property or a child no node takes, and a node in braces dropped; each of
  # its values, and each property, dropped, added, or replaced by each of
  # #tries.
  class Cases
    # Strings that each value and property is tried with where the schema
    # takes them: the edges of the rules CrossLint's files follow.
    PROBES = [
      "x",
      " x",
      "x ",
      "a b",
      "a\tb",
      "a\nb",
      "a\vb",
      "a\fb",
      "a\rb",
      "a\u0000b",
      "a\u00a0b",
      "a\u2028b",
      "primary",
      "help",
      "Help",
      "update",
      "track-debt",
      "debt",
      "angular",
      "debt/has-debt",
      "a/b",
      "/a",
      "./a",
      "../a",
      "https://github.com/OWNER/REPO",
      "v1.2.0",
      "1",
      "1.2",
      "1.2.3",
      "1.2.3.4",
      "01.2",
      "1.",
      ".1",
      "1..2",
      "v1",
      ">=1.2",
      "~> 1.2",
      "1.2-rc.1",
      "1.2\n",
      "\u0661",
      "src/{path}.js",
      "{path}",
      "{name}",
      "{path}/{name}.js",
      "{function}",
      "{nope}",
      "{}",
      "{",
      "}",
      "a{b",
      "a}b",
      "{{path}}",
      "src\\{path}.js",
      "{pa\\th}",
      "^export ",
      "(",
      ")",
      "[a",
      "a{2}",
      "a{2,3}",
      "\\{",
      "\\h",
      "\\H",
      "\\v",
      "\\pL",
      "\\p{L}",
      "\\Q",
      "\\A",
      "(?m)a",
      "(?m:a)",
      "(?i)a",
      "{,3}",
      "[[:alpha:]]",
      "(?<path>a)",
      "(?<name>a)",
      "(?<function>a)",
      "{function}(?<function>a)",
      "-n --dry-run",
      "--dry-run",
      "-n",
      "--dry-run <file>",
      "<file> --dry-run",
      "-n --dry-run <file>",
      "--a --b",
      "-n -m --x",
      "--Dry-run",
      "---x",
      "--",
      "--x-",
      "-nn --x",
      "--x <File>",
      "--x <>",
      "--x <f",
      " --x",
      "--x ",
      "--x\t-n",
      "--x\n-n",
      "--x\v-n",
      "--x\f-n",
      "--x\r-n",
      "--x\u0000-n",
      "--x\u00a0-n",
      "--x\u0085-n",
      "--x,-n",
      "error",
      "warning",
      "Error",
      "all",
      "none",
      "normal",
      "quiet",
      "silent",
      "node",
      "ruby",
      "rules/declarations.mjs",
    ].uniq.freeze

    # What each value and property is tried with wherever it is: empty and
    # blank strings, white space and control characters, and a value of
    # each type but a string.
    EDGES = ["", " ", "\t", "\u0000", "\u00a0", "x\ny", true, false, 1, 1.5, nil].freeze

    # What the example's own value is bent with, at its front and its end.
    BENDS = [" ", "\n", "\u0000", "\u00a0", ".", "/", "\\", "-", "{", "}", "A"].freeze

    def initialize(schema, seeds)
      @schema = schema
      @seeds = seeds
      @done = Set.new
    end

    def all
      @seeds.flat_map do |name, examples|
        examples.each_with_index.flat_map do |example, index|
          label = "#{name} ##{index + 1}"
          [[label, [example]], *changes(example, @schema.definitions.fetch(name), [], label, [name])].map do |how, changed|
            Case.new(label: how, nodes: changed)
          end
        end
      end
    end

    # Each change of the node at +path+ in +root+ and its children, once for
    # each part the schema defines (+where+), as [label, the top-level nodes
    # it gives].
    private def changes(root, definition, path, label, where)
      node = path.reduce(root) { |at, index| at.children.fetch(index) }
      edit = -> (how, &block) { ["#{label}: #{how}", replace(root, path, &block)] }
      found = (@done.add?(where) ? structure(edit, path.empty?) + values(node, definition, edit) : []) + props(node, definition, edit, where)
      found + node.children.each_with_index.flat_map do |child, index|
        changes(root, definition.child(child.name) || definition, [*path, index], "#{label} > #{child.name}", [*where, child.name])
      end
    end

    private def structure(edit, root)
      nope = KdlSchema::Node.new(name: "nope", type: nil, values: [], props: {}, children: [])
      [
        *([edit.call("dropped") { [] }] unless root),
        edit.call("twice") { |own| [own, own] },
        edit.call("renamed") { |own| [own.with(name: "nope")] },
        edit.call("annotated") { |own| [own.with(type: "t")] },
        edit.call("annotated (crosslint)") { |own| [own.with(type: "crosslint")] },
        edit.call("with a property no node takes") { |own| [own.with(props: own.props.merge("nope" => KdlSchema::Value.new(value: 1, type: nil)))] },
        edit.call("with a child no node takes") { |own| [own.with(children: [*own.children, nope])] },
        edit.call("with no values") { |own| [own.with(values: [])] },
        edit.call("with a value more") { |own| [own.with(values: [*own.values, own.values.first || KdlSchema::Value.new(value: "x", type: nil)])] },
      ]
    end

    private def values(node, definition, edit)
      node.values.each_with_index.flat_map do |given, index|
        which = (index == 0) ? "its value" : "its value #{index + 1}"
        set = -> (own, value) { own.with(values: own.values.dup.tap { |values| values[index] = value }) }
        tries(definition.values&.check, given.value).map do |raw|
          edit.call("#{which} as #{raw.inspect}") { |own| [set.call(own, KdlSchema::Value.new(value: raw, type: nil))] }
        end + [edit.call("#{which} annotated") { |own| [set.call(own, given.with(type: "t"))] }]
      end
    end

    private def props(node, definition, edit, where)
      keys = definition.props.keys.compact | node.props.keys
      keys.flat_map do |key|
        next [] unless @done.add?([*where, "#{key}="])

        check = definition.props[key]&.check || definition.props[nil]&.check
        given = node.props.fetch(key, KdlSchema::Value.new(value: "x", type: nil))
        tries(check, given.value).map do |raw|
          edit.call("#{key}= as #{raw.inspect}") { |own| [own.with(props: own.props.merge(key => KdlSchema::Value.new(value: raw, type: nil)))] }
        end + [
          edit.call("without #{key}=") { |own| [own.with(props: own.props.except(key))] },
          edit.call("#{key}= annotated") { |own| [own.with(props: own.props.merge(key => given.with(type: "t")))] },
          edit.call("#{key}= annotated (crosslint)") { |own| [own.with(props: own.props.merge(key => given.with(type: "crosslint")))] },
        ]
      end
    end

    # What a value or property the schema checks with +check+, given as
    # +given+, is tried with: each of PROBES the schema takes there, the
    # schema's choices for it, EDGES, and +given+ bent at either end by each
    # of BENDS, cut short at either end, and in capitals.
    private def tries(check, given)
      taken = PROBES.select { |probe| check.nil? || check.fault(KdlSchema::Value.new(value: probe, type: nil)).nil? }
      bent = given.is_a?(String) ? [*BENDS.flat_map { |bend| ["#{bend}#{given}", "#{given}#{bend}"] }, given[1..], given[0...-1], given.upcase] : []
      [*taken, *check&.choices, *EDGES, *bent].uniq
    end

    # The top-level nodes once the node at +path+ under +root+ is replaced
    # by what the block gives for it.
    private def replace(root, path, &block)
      return block.call(root) if path.empty?

      index, *rest = path
      [root.with(children: root.children.each_with_index.flat_map { |child, at| (at == index) ? replace(child, rest, &block) : [child] })]
    end
  end

  # A kind of document the schema takes and CrossLint's reader refuses, by
  # a rule KDL Schema can't state: +reason+ says which, and +message+
  # matches the reader's refusal.
  Known = Data.define(:reason, :message)

  # The tests each schema's test runs. The test class gives SCHEMA, the
  # schema's path; REFERENCE, its reference's; KNOWN, the Known kinds of
  # document the two may differ on; SECTIONS, the heading of the
  # reference's section about each top-level node; and +refusal+, the
  # reader's refusal of a document's text, or nil when it takes the text.
  module Tests
    # The first column's heading of each table in a reference that lists
    # parts of the file.
    PART_TABLES = %w[Child Property Condition Line].freeze

    def schema = @schema ||= KdlSchema::Schema.load(self.class::SCHEMA)

    def seeds = @seeds ||= KdlSchemaContract.seeds(self.class::REFERENCE)

    def test_crosslint_reads_what_the_schema_takes
      differences = []
      used = Set.new
      Cases.new(schema, seeds).all.each do |kase|
        faults = schema.faults_in(kase.nodes)
        message = refusal(kase.text)
        next if faults.empty? == message.nil?

        known = self.class::KNOWN.find { |each| faults.empty? && each.message.match?(message) }
        used << known if known
        differences << "#{kase.label}: the schema says #{faults.first || 'yes'}; CrossLint says #{message || 'yes'}" unless known
      end

      assert_empty differences, differences.join("\n")
      assert_empty self.class::KNOWN - used.to_a, "a known difference that no case shows any more: drop it"
    end

    def test_the_reference_shows_every_node_and_property_of_the_schema_in_an_example
      shown = example_parts(seeds.values.flatten, schema.definitions)
      defined = parts(schema.definitions)

      assert_empty defined - shown, "the schema has these, and no example in #{self.class::REFERENCE} shows them"
      assert_empty shown - defined, "the reference's examples show these, and the schema has none"
    end

    def test_the_reference_names_every_part_the_schema_has_under_each_node
      missing = schema.definitions.flat_map do |name, definition|
        spans = section(name).scan(/`([^`\n]+)`/).flatten
        names(definition).uniq.reject { |part| spans.any? { |span| names?(span, part) } }.map { |part| "#{name}: #{part}" }
      end

      assert_empty missing, "the schema has these, and the reference's section about the node doesn't name them in code"
    end

    def test_the_reference_tables_list_only_parts_the_schema_has
      known = schema.definitions.keys + schema.definitions.values.flat_map { |definition| names(definition) }
      listed = tables.flat_map { |rows| rows.filter_map { |row| row[/\A\| `([a-z-]+=?)/, 1] } }

      refute_empty listed
      assert_empty listed.uniq - known, "the reference's tables list these, and the schema has no such part"
    end

    # Each part of the schema, a node or a property, by its path from the
    # document, with * for a node or a property of any name. A level that
    # another's ref= gives has the path of its first place.
    private def parts(definitions, trail = [], seen = Set.new.compare_by_identity)
      return [] unless seen.add?(definitions)

      definitions.values.flat_map do |definition|
        path = [*trail, definition.name || "*"]
        [path, *definition.props.keys.map { |key| [*path, "#{key || '*'}="] }, *parts(definition.children || {}, path, seen)]
      end
    end

    # The same of the examples' nodes, each read by the definition of its
    # level that the schema gives it.
    private def example_parts(nodes, definitions, trail = [], places = level_places)
      at = places.fetch(definitions) { trail }
      nodes.flat_map do |node|
        definition = definitions[node.name] || definitions[nil]
        path = [*at, definition.name || "*"]
        props = node.props.keys.map { |key| [*path, "#{definition.props.key?(key) ? key : '*'}="] }
        [path, *props, *example_parts(node.children, definition.children || {}, path, places)]
      end
    end

    # The path of the first place of each level of the schema, by the
    # level itself.
    private def level_places(definitions = schema.definitions, trail = [], found = {}.compare_by_identity)
      return found if found.key?(definitions)

      found[definitions] = trail
      definitions.each_value { |definition| level_places(definition.children, [*trail, definition.name || "*"], found) if definition.children }
      found
    end

    # The names under +definition+, as the reference writes them: each
    # named node, each named property with its =, and each choice of a
    # value.
    private def names(definition, seen = Set.new.compare_by_identity)
      choices = [*definition.values&.check&.choices, *definition.props.values.flat_map { |prop| prop.check.choices.to_a }]
      own = [*definition.props.keys.compact.map { |key| "#{key}=" }, *choices]
      children = definition.children
      return own unless children && seen.add?(children)

      own + children.values.flat_map { |child| [*child.name, *names(child, seen)] }
    end

    # Whether a code span names a part: a node or a choice as the span, or
    # as its first word, and a property as the span with or without its =,
    # or with a value after its =, at the start of the span or after a
    # space. A choice may be a property's value, as in severity="error".
    private def names?(span, part)
      return [span.delete_suffix("="), part.delete_suffix("=")].uniq.size == 1 || span.match?(/(\A| )#{Regexp.escape(part)}/) if part.end_with?("=")

      span == part || span.start_with?("#{part} ") || span.include?(%(="#{part}"))
    end

    # The reference's text about the top-level node +name+: its section, as
    # SECTIONS names the section's heading.
    private def section(name)
      heading = self.class::SECTIONS.fetch(name) { flunk "SECTIONS has no heading for #{name}" }
      sections.fetch(heading) { flunk "#{self.class::REFERENCE} has no section ## #{heading}" }
    end

    private def sections = File.read(self.class::REFERENCE).split(/^(?=## )/).to_h { |text| [text[/\A## (.+)$/, 1], text] }

    # The rows of each table in the reference whose first column lists
    # parts of the file, by PART_TABLES.
    private def tables
      File.read(self.class::REFERENCE).scan(/^\| ([A-Za-z]+) \|.*\n\|[- |]+\|\n((?:\|.*\n)*)/).filter_map do |heading, rows|
        rows.lines if PART_TABLES.include?(heading)
      end
    end
  end
end
# SPDX-SnippetEnd
