# frozen_string_literal: true

require_relative "kdl_document"
require "fileutils"
require_relative "replace_file"
require_relative "kdl_configuration/reader"
require_relative "kdl_configuration/renderer"

module CrossLint
  module Adapters
    class KDLConfiguration
      FILE = ".config/crosslint/config.kdl"

      def file = FILE

      def exist?(root)
        folder!(root)
        File.file?(File.join(root, FILE))
      end

      def write(root, configuration)
        folder!(root)
        path = File.join(root, FILE)
        FileUtils.mkdir_p(File.dirname(path))
        ReplaceFile.call(path, Renderer.new(configuration).text)
      rescue Errno::EACCES
        raise denied("written")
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

      def read(root) = Reader.new(KDLDocument.load(existing(root), FILE)).configuration

      def set_refs(root, refs)
        path = existing(root)
        source = KDLDocument.source(path)
        document = KDLDocument.new(source, FILE)
        changes = document.nodes.filter_map do |node|
          ref = refs[identity(node)] if node.name == "plugin"
          [ref_bytes(document, node), ref] if ref
        end #: Array[[Range[Integer], String]]
        # Last first, so that a change doesn't move the ones before it.
        changes.reverse_each { |bytes, ref| source.bytesplice(bytes, ref) }
        ReplaceFile.call(path, source) unless changes.empty?
      rescue Errno::EACCES
        raise denied("replaced")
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

      private def denied(done)
        Core::Mistake.new("couldn't be #{done}, since permission was denied; close any program that has it open, and run again", place: Core::Place.new(file: FILE))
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
    end
  end
end
