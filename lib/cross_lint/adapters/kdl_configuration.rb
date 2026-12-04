# frozen_string_literal: true

require_relative "kdl_document"
require "fileutils"
require_relative "replace_file"

module CrossLint
  module Adapters
    class KDLConfiguration
      FILE = ".config/crosslint/config.kdl"

      NODES = %w[plugin policy warnings verbosity crosslint].freeze

      WARNINGS = %w[all none error].freeze

      VERBOSITIES = %w[normal quiet silent].freeze

      SEVERITIES = %w[error warning].freeze

      # What a string can't hold as it is. KDL has a short escape for some,
      # and writes any other as \u{HEX}.
      ESCAPED = /[\\"\p{Cc}\p{Zl}\p{Zp}]/

      ESCAPES = { "\\" => "\\\\", "\"" => "\\\"", "\n" => "\\n", "\r" => "\\r", "\t" => "\\t" }.freeze

      def file = FILE

      def exist?(root)
        folder!(root)
        File.file?(File.join(root, FILE))
      end

      def write(root, configuration)
        folder!(root)
        path = File.join(root, FILE)
        FileUtils.mkdir_p(File.dirname(path))
        ReplaceFile.call(path, render(configuration))
      rescue Errno::EACCES
        raise Core::Mistake.new("couldn't be written, since permission was denied; close any program that has it open, and run again", place: Core::Place.new(file: FILE))
      end

      def restore_point(root)
        folder!(root)
        path = File.join(root, FILE)
        bytes = File.binread(path) if File.file?(path)
        made = missing(File.dirname(path))
        lambda do
          bytes ? ReplaceFile.call(path, bytes) : FileUtils.rm_f(path)
          made.each { |folder| Dir.rmdir(folder) }
        rescue SystemCallError => error
          raise Core::Mistake.new("couldn't be put back as it was: #{error.message}", place: Core::Place.new(file: FILE))
        end
      end

      def find_root(start)
        raise Core::Mistake, "no folder #{start}" unless File.directory?(start)

        folder = File.expand_path(start)
        until File.file?(File.join(folder, FILE))
          parent = File.dirname(folder)
          return if parent == folder

          folder = parent
        end
        folder
      end

      def minimum(root) = KDLDocument.minimum(KDLDocument.source(existing(root)), FILE)

      def read(root)
        document = KDLDocument.load(existing(root), FILE)
        document.whole_minimum
        document.nodes.each do |node|
          next if NODES.include?(node.name)

          raise document.mistake(Core::Spelling.unknown("node", node.name, NODES), node)
        end
        Core::Configuration.new(file: FILE, plugins: nodes(document, "plugin").map { |node| plugin(document, node) },
          policies: nodes(document, "policy").map { |node| policy(document, node) },
          warnings: mode(document, "warnings", WARNINGS), verbosity: mode(document, "verbosity", VERBOSITIES))
      end

      def set_refs(root, refs)
        path = existing(root)
        source = KDLDocument.source(path)
        document = KDLDocument.new(source, FILE)
        plugins = document.nodes.select { |node| node.name == "plugin" && refs.key?(identity(node)) }
        # Last first, so that a change doesn't move the ones before it.
        changes = plugins.map { |node| [ref_bytes(document, node), refs.fetch(identity(node))] } #: Array[[Range[Integer], String]]
        changes.reverse_each { |bytes, ref| source.bytesplice(bytes, ref) }
        ReplaceFile.call(path, source) unless plugins.empty?
      rescue Errno::EACCES
        raise Core::Mistake.new("couldn't be replaced, since permission was denied; close any program that has it open, and run again", place: Core::Place.new(file: FILE))
      end

      # The path of the configuration of `root`, which has one.
      private def existing(root)
        path = File.join(root, FILE)
        raise Core::Mistake.new("doesn't exist", place: Core::Place.new(file: FILE)) unless File.file?(path)

        path
      end

      private def missing(folder) = File.directory?(folder) ? [] : [folder, *missing(File.dirname(folder))]

      private def folder!(root)
        raise Core::Mistake, "no folder #{root}" unless File.directory?(root)
      end

      # The configuration as KDL: its plugins with their settings, then its
      # policy lines, then its modes, a blank line between the kinds.
      private def render(configuration)
        plugins = configuration.plugins.map do |listed|
          properties = { "ref" => listed.ref, "path" => listed.path }.compact
          node("plugin", [listed.name], properties, listed.settings, 0)
        end
        policies = configuration.policies.map do |policy|
          properties = {} #: Hash[String, untyped]
          properties["enabled"] = policy.enabled unless policy.enabled.nil?
          properties["severity"] = policy.severity.to_s if policy.severity
          node("policy", [policy.name], properties, [], 0)
        end
        modes = { "warnings" => configuration.warnings, "verbosity" => configuration.verbosity }.filter_map do |name, mode|
          node(name, [mode.to_s], {}, [], 0) if mode
        end
        [plugins, policies, modes].reject(&:empty?).map(&:join).join("\n")
      end

      private def node(name, arguments, properties, children, depth)
        indent = "  " * depth
        head = [name, *arguments.map { |each| value(each) }, *properties.map { |key, each| "#{key}=#{value(each)}" }].join(" ")
        return "#{indent}#{head}\n" if children.empty?

        inside = children.map { |child| node(child.name, child.arguments, child.properties, child.children, depth + 1) }
        "#{indent}#{head} {\n#{inside.join}#{indent}}\n"
      end

      private def value(each)
        case each
        when String then %("#{each.gsub(ESCAPED) { |char| ESCAPES.fetch(char) { format('\\u{%x}', char.ord) } }}")
        when true then "#true"
        when false then "#false"
        when nil then "#null"
        else raise(ArgumentError, "can't write #{each.inspect} as a KDL value")
        end
      end

      # What a plugin node is listed as: its name, and its path.
      private def identity(node) = [node.arguments.first, node.properties["path"]]

      # The bytes of the text of the ref of `node`, between its quotes,
      # which are all that changes.
      private def ref_bytes(document, node)
        unless node.properties["ref"].is_a?(String)
          raise Core::Mistake.new("plugin #{node.arguments.first.dump} has no ref= with a string to rewrite", place: node.place)
        end

        document.plain_string(node, "ref")
      end

      private def nodes(document, name) = document.nodes.select { |node| node.name == name }

      private def plugin(document, node)
        name = document.string(node, "plugin NAME { ... }")
        document.properties(node, %w[ref path])
        Core::ListedPlugin.new(name:, ref: document.string_property(node, "ref"), path: document.string_property(node, "path"),
          settings: node.children.map { |child| setting(child) }, place: node.place)
      end

      private def setting(node)
        Core::Setting.new(name: node.name, arguments: node.arguments, properties: node.properties,
          children: node.children.map { |child| setting(child) }, place: node.place)
      end

      private def policy(document, node)
        name = document.string(node, "policy PLUGIN/POLICY enabled=#false")
        document.properties(node, %w[enabled severity])
        document.children(node, [])
        enabled = document.boolean_property(node, "enabled")
        severity = document.string_property(node, "severity")
        if enabled.nil? && severity.nil?
          raise document.mistake("policy #{name.dump} changes nothing; give it enabled=#false or severity=", node)
        end

        Core::PolicySetting.new(name:, enabled:, severity: severity && document.choice(node, "severity", severity, SEVERITIES),
          place: node.place)
      end

      private def mode(document, name, choices)
        found = nodes(document, name)
        again = found.at(1)
        raise document.mistake("#{name} is set twice; the first is on line #{found.fetch(0).place.line}", again) if again

        node = found.first
        return unless node

        value = document.string(node, "#{name} MODE")
        document.properties(node, [])
        document.children(node, [])
        document.choice(node, name, value, choices)
      end
    end
  end
end
