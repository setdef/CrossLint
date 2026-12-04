# frozen_string_literal: true

require_relative "../usage_spec"
require_relative "kdl_document"
require_relative "kdl_plugin_manifests/reader"

module CrossLint
  module Adapters
    class KDLPluginManifests
      FILE = "plugin.kdl"

      NODES = %w[artifact artifacts policy rule helper setting command step crosslint].freeze

      GROUPS = { "all" => Core::Condition::All, "any" => Core::Condition::Any }.freeze

      CONDITIONS = ["piece-exists", "not", *GROUPS.keys].freeze

      SEVERITIES = %w[error warning].freeze

      # The one type annotation a manifest reads: a helper's command=,
      # written (crosslint)"ruby", runs the helper on CrossLint's
      # Ruby, where no project command could ever be found.
      TYPED = { "helper" => { "command" => ["crosslint"] } }.freeze

      # What a helper's command=(crosslint) may name: the runtimes
      # CrossLint carries.
      CARRIED = ["ruby"].freeze

      HELPER = "helper NAME command=COMMAND file=FILE"

      GONE = "ruby= is gone; declare the file as a helper on CrossLint's Ruby, " \
        "helper NAME command=(crosslint)\"ruby\" file=FILE, and write %s helper=NAME"

      FLAG_MISTAKE = "flag isn't a node CrossLint reads outside a command: a plugin adds commands under its own name, " \
        "as in command NAME help=TEXT, and flags only to its commands, as in flag \"-n --name\" help=TEXT inside one; it adds no flag to crosslint check"

      def file = FILE

      def minimum(root, folder)
        path = File.join(root, folder, FILE)
        KDLDocument.minimum(KDLDocument.source(path), shown(folder), typed: TYPED) if File.file?(path)
      end

      def read(root, folder)
        path = File.join(root, folder, FILE)
        return unless File.file?(path)

        document = KDLDocument.load(path, shown(folder), typed: TYPED)
        document.whole_minimum
        document.nodes.each do |node|
          next if NODES.include?(node.name)
          raise document.mistake(FLAG_MISTAKE, node) if node.name == "flag"

          raise document.mistake(Core::Spelling.unknown("node", node.name, NODES), node)
        end
        Reader.new(document).manifest
      end

      # A helper on CrossLint's Ruby: its file runs in CrossLint,
      # as the Ruby of the rules and the artifacts that name it.
      class Carried < Data.define(:name, :file, :place); end

      # The manifest's path, as messages name it: relative to `root`.
      private def shown(folder) = folder.empty? ? FILE : "#{folder}/#{FILE}"
    end
  end
end
