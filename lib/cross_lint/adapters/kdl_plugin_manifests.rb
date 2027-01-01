# frozen_string_literal: true

require_relative "kdl_document"
require_relative "kdl_plugin_manifests/reader"

module CrossLint
  module Adapters
    class KDLPluginManifests
      FILE = "plugin.kdl"

      NODES = %w[artifact artifacts policy rule helper setting command step crosslint].freeze

      SEVERITIES = %w[error warning].freeze

      # No project command could ever be found on CrossLint's Ruby, so a
      # helper needs this annotation to run there.
      TYPED = { "helper" => { "command" => ["crosslint"] } }.freeze

      CARRIED = ["ruby"].freeze

      HELPER = "helper NAME command=COMMAND file=FILE"

      GONE = "ruby= is gone; declare the file as a helper on CrossLint's Ruby, " \
        "helper NAME command=(crosslint)\"ruby\" file=FILE, and write %s helper=NAME"

      FLAG_MISTAKE = "flag isn't a node CrossLint reads outside a command: a plugin adds commands under its own name, " \
        "as in command NAME help=TEXT, and flags only to its commands, as in flag \"-n --name\" help=TEXT inside one; it adds no flag to crosslint check"

      def file = FILE

      def exist?(root, folder) = File.file?(File.join(root, folder, FILE))

      def minimum(root, folder, repository: nil)
        path = File.join(root, folder, FILE)
        KDLDocument.load(path, shown(folder), typed: TYPED, repository:).minimum if exist?(root, folder)
      end

      def read(root, folder, repository: nil)
        path = File.join(root, folder, FILE)
        return unless exist?(root, folder)

        Reader.new(KDLDocument.load(path, shown(folder), typed: TYPED, repository:)).manifest
      end

      private def shown(folder) = folder.empty? ? FILE : "#{folder}/#{FILE}"
    end
  end
end
