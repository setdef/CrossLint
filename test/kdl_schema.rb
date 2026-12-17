# frozen_string_literal: true

require "ferro/kdl"

# SPDX-SnippetBegin
# SPDX-License-Identifier: MIT
# SPDX-SnippetCopyrightText: 2026 setdef
# SPDX-SnippetComment: Ported from Fledge (https://github.com/setdef/Fledge), test/support/kdl_schema.rb at v0.30.0. The port reads KDL with ferro-kdl in place of the kdl gem, into nodes of its own; reads a node definition with no name, a prop with no key, min-length, and children's id= and ref=; refuses a second value node; and takes the schema's path as an argument.

# A reader of the part of KDL Schema 1.0.0 (kdl-org/kdl's SCHEMA-SPEC.md)
# that the schemas in docs/reference use, and a judge of whether a KDL
# document conforms to one. No maintained KDL Schema validator exists for
# Ruby, and ferro-kdl has none, so the tests carry this one. It refuses a
# schema node it does not read, so that no constraint goes unchecked.
#
# Readings the specification leaves open, which each schema's header
# states: a node definition with no value node takes no values, with no prop
# node no properties, and with no children node no children; a node
# definition with no name stands for every node of its level, and a prop
# with no key for every property of its node; a value node with no min or
# max takes any number, and one with no type any type; a value matches every
# pattern given; and a pattern is read as ECMAScript reads one without
# flags: it matches anywhere in the text, and ^ and $ are the text's start
# and end. A children node's ref= names another's id= as [id="NAME"], the
# one form of KDL Query this reader reads.
module KdlSchema
  # A schema node this reader does not read, or a pattern outside the
  # dialect Ruby and ECMAScript read alike.
  class Unread < StandardError; end

  # A node of a document: its +name+, its +type+ annotation or nil, its
  # +values+, its +props+ by key, the last of a key winning as in KDL, and
  # its +children+.
  Node = Data.define(:name, :type, :values, :props, :children)

  # A value or a property's value, a Ruby string, number, boolean, or nil,
  # with its +type+ annotation or nil.
  Value = Data.define(:value, :type)

  # The nodes of +text+, a KDL 2 document, read with ferro-kdl as
  # CrossLint reads them.
  def self.parse(text) = Ferro::Kdl::KdlDocument.parse(text).nodes.map { |node| node(node) }

  def self.node(node)
    props = node.entries.select(&:name).to_h { |entry| [entry.name.value, value(entry)] }
    Node.new(name: node.name.value, type: node.ty&.value, values: node.entries.reject(&:name).map { |entry| value(entry) }, props:,
      children: node.children&.nodes.to_a.map { |child| node(child) })
  end

  def self.value(entry)
    raw = entry.value
    Value.new(value: raw.as_string || raw.as_integer || raw.as_float || raw.as_bool, type: entry.ty&.value)
  end

  private_class_method :node, :value

  # A pattern, compiled for Ruby as ECMAScript reads it.
  module Pattern
    # Escapes that ECMAScript and Ruby read alike.
    SAME = %w[\\ / . - ^ $ * + ? ( ) [ ] { } | " t n v f r d x].freeze

    def self.compile(source)
      out = +""
      in_class = false
      chars = source.chars
      index = 0
      while index < chars.size
        char = chars[index]
        if char == "\\"
          following = chars[index + 1]
          raise Unread, "#{source}: the escape \\#{following} differs between Ruby and ECMAScript" unless SAME.include?(following)

          out << char << following
          index += 2
          next
        end
        out << translate(char, in_class, source, chars[index + 1, 2].join)
        in_class = true if char == "[" && !in_class
        in_class = false if char == "]" && in_class && chars[index - 1] != "["
        index += 1
      end
      Regexp.new(out)
    end

    def self.translate(char, in_class, source, following)
      return char if in_class
      raise Unread, "#{source}: . differs between Ruby and ECMAScript; write a class" if char == "."
      raise Unread, "#{source}: (?#{following[1]} is not read alike" if char == "(" && following.start_with?("?") && !":=!".include?(following[1].to_s)

      { "^" => "\\A", "$" => "\\z" }.fetch(char, char)
    end
  end

  # What each type of the schema takes.
  TYPES = {
    "string" => -> (raw) { raw.is_a?(String) },
    "number" => -> (raw) { raw.is_a?(Numeric) },
    "boolean" => -> (raw) { [true, false].include?(raw) },
  }.freeze

  # The checks on one value or property: its +types+ (nil for any), the
  # +choices+ of an enum, its +patterns+, its +shortest+ and +longest+
  # length, and the +tag+ patterns its type annotation must match.
  Check = Data.define(:types, :choices, :patterns, :shortest, :longest, :tag) do
    # Why +value+, a Value, fails the check, or nil.
    def fault(value)
      raw = value.value
      return "has the type annotation (#{value.type})" if value.type && !tag&.all? { |pattern| value.type.match?(pattern) }
      return "is not a #{types.join(' or ')}" if types&.none? { |type| TYPES.fetch(type).call(raw) }
      return "is not one of #{choices.inspect}" if choices && !choices.include?(raw)
      return nil unless raw.is_a?(String)
      return "is shorter than #{shortest}" if shortest && raw.length < shortest
      return "is longer than #{longest}" if longest && raw.length > longest

      "does not match #{patterns.find { |pattern| !raw.match?(pattern) }.inspect}" unless patterns.all? { |pattern| raw.match?(pattern) }
    end
  end

  # A node's values: how many, at least +min+ and at most +max+, and the
  # Check each passes.
  Values = Data.define(:min, :max, :check)

  # A property: its key, nil for every property of the node, whether it is
  # +required+, and its Check.
  Prop = Data.define(:key, :required, :check)

  # A node's definition: its +name+, nil for every node of its level, how
  # many of it a level holds, the patterns of its +tag+ (nil for none
  # given), its Values (nil for none), its Props by key, and its children's
  # definitions by name (nil for no children).
  Definition = Data.define(:name, :min, :max, :tag, :values, :props, :children) do
    # The definition of the child named +name+, or nil.
    def child(name) = children && (children[name] || children[nil])
  end

  # A schema: the definitions of the document's own nodes.
  class Schema
    def self.load(path) = new(Reader.new.definitions(KdlSchema.parse(File.read(path))))

    def initialize(definitions)
      @definitions = definitions
    end

    attr_reader :definitions

    # Every fault of +text+, a KDL 2 document, each with where it is; empty
    # when the document conforms.
    def faults(text) = faults_in(KdlSchema.parse(text))

    # The same of the document whose top-level nodes are +nodes+.
    def faults_in(nodes) = level(nodes, @definitions, [], top: true)

    private def level(nodes, definitions, trail, top: false)
      faults = nodes.flat_map { |node| node_faults(node, definitions[node.name] || definitions[nil], [*trail, node.name], top) }
      definitions.each_value do |definition|
        count = nodes.count { |node| definition.name.nil? || node.name == definition.name }
        where = [*trail, definition.name || "any node"].join(" > ")
        faults << "#{where}: #{count} of it, not #{definition.min} to #{definition.max}" unless count.between?(definition.min, definition.max)
      end
      faults
    end

    private def node_faults(node, definition, trail, top)
      where = trail.join(" > ")
      return ["#{where}: no such node"] unless definition

      faults = []
      faults << "#{where}: has the type annotation (#{node.type})" if node.type && (definition.tag ? !definition.tag.all? { |pattern| node.type.match?(pattern) } : top)
      faults.concat(value_faults(node, definition.values, where))
      faults.concat(prop_faults(node, definition.props, where))
      return faults + ["#{where}: takes no children"] if definition.children.nil? && !node.children.empty?

      faults + level(node.children, definition.children || {}, trail)
    end

    private def value_faults(node, values, where)
      return node.values.empty? ? [] : ["#{where}: takes no values"] if values.nil?

      faults = node.values.filter_map { |value| (fault = values.check.fault(value)) && "#{where}: the value #{value.value.inspect} #{fault}" }
      count = node.values.size
      faults << "#{where}: #{count} values, not #{values.min} to #{values.max}" unless count.between?(values.min, values.max)
      faults
    end

    private def prop_faults(node, props, where)
      every = props[nil]
      faults = node.props.flat_map do |key, value|
        checks = [props[key], every].compact
        next ["#{where}: no property #{key}="] if checks.empty?

        checks.filter_map { |prop| (fault = prop.check.fault(value)) && "#{where}: #{key}= #{fault}" }
      end
      faults + props.values.select(&:required).reject { |prop| node.props.key?(prop.key) }.map { |prop| "#{where}: needs #{prop.key}=" }
    end
  end

  # Reads a schema's KDL into definitions, refusing what it does not read.
  class Reader
    # The one form of a children node's ref= this reader reads.
    REF = /\A\[id="([^"]+)"\]\z/

    def initialize
      @ids = {}
    end

    def definitions(nodes)
      document = nodes.fetch(0)
      raise Unread, "the schema's one node is document" unless nodes.size == 1 && document.name == "document"

      only(document, %w[info node])
      named(document.children.select { |child| child.name == "node" })
    end

    private def named(nodes, into = {})
      nodes.each do |node|
        found = definition(node)
        raise Unread, "#{found.name || 'a node with no name'}: defined twice at one level" if into.key?(found.name)

        into[found.name] = found
      end
      raise Unread, "a node with no name stands beside named ones" if into.key?(nil) && into.size > 1

      into
    end

    private def definition(node)
      only(node, %w[min max tag value prop children], props: %w[description])
      Definition.new(name: node.values.first&.value, min: number(node, "min", 0), max: number(node, "max", Float::INFINITY),
        tag: tag(node), values: values(child(node, "value")), props: props(node), children: children(child(node, "children")))
    end

    private def children(node)
      return nil unless node

      only(node, %w[node], props: %w[description id ref])
      ref = node.props["ref"]&.value
      return referred(node, ref) if ref

      into = {}
      id = node.props["id"]&.value
      @ids[id] = into if id
      named(node.children, into)
    end

    private def referred(node, ref)
      raise Unread, "children ref=#{ref}: a children node with ref= holds nothing else" unless node.children.empty? && node.props.size == 1

      @ids.fetch(ref[REF, 1]) { raise Unread, "children ref=#{ref}: this reader reads only [id=\"NAME\"], after the children node with that id" }
    end

    private def values(node)
      return nil unless node

      only(node, %w[min max type enum pattern min-length max-length tag], props: %w[description])
      Values.new(min: number(node, "min", 0), max: number(node, "max", Float::INFINITY), check: check(node))
    end

    private def props(node)
      node.children.select { |each| each.name == "prop" }.each_with_object({}) do |each, found|
        only(each, %w[required type enum pattern min-length max-length tag], props: %w[description])
        key = each.values.first&.value
        raise Unread, "prop #{key}: defined twice" if found.key?(key)

        found[key] = Prop.new(key:, required: child(each, "required")&.values&.first&.value == true, check: check(each))
      end
    end

    private def check(node)
      Check.new(types: arguments(node, "type"), choices: arguments(node, "enum"), patterns: (arguments(node, "pattern") || []).map { |source| Pattern.compile(source) },
        shortest: child(node, "min-length")&.values&.first&.value, longest: child(node, "max-length")&.values&.first&.value, tag: tag(node))
    end

    private def tag(node)
      found = child(node, "tag") or return nil
      only(found, %w[pattern])
      (arguments(found, "pattern") || []).map { |source| Pattern.compile(source) }
    end

    private def child(node, name)
      found = node.children.select { |each| each.name == name }
      raise Unread, "#{node.name} #{node.values.map(&:value).join(' ')}: this reader reads one #{name} node, not #{found.size}" if found.size > 1

      found.first
    end

    private def arguments(node, name) = child(node, name)&.values&.map(&:value)

    private def number(node, name, default) = child(node, name)&.values&.first&.value || default

    private def only(node, names, props: [])
      unread = node.children.map(&:name).find { |name| !names.include?(name) } || node.props.keys.find { |key| !props.include?(key) }
      raise Unread, "#{node.name} #{node.values.map(&:value).join(' ')}: this reader does not read #{unread}" if unread
    end
  end
end
# SPDX-SnippetEnd
