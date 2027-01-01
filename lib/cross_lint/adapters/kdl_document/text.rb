# frozen_string_literal: true

require "ferro/kdl"

module CrossLint
  module Adapters
    class KDLDocument
      class Text
        PLAIN = /\A[^"#]*(#*)"([^"\n\r]*)"\1\z/

        NONE = {} #: Hash[String, Array[String]]
        NONE.freeze

        def initialize(source, whole, typed)
          @source = source
          @whole = whole
          @typed = typed
          @parsed = parse.nodes
        end

        def nodes = @parsed.map { |node| top(node) }

        def first_called(name, property)
          # A file for a newer CrossLint may have what this one can't read, so
          # no other node or entry is converted.
          found = @parsed.find { |node| node.name.value == name }
          only(found, property) if found
        end

        def first_name = @parsed.fetch(0).name.value

        def first_strings(name)
          # No node is converted, so no mistake is raised that would name one.
          @parsed.filter_map { |node| node.entries.find { |entry| !entry.name }&.value&.as_string if node.name.value == name }
        end

        def plain_string(node, name)
          span = node.property_spans.fetch(name)
          value = node.properties.fetch(name)
          found = PLAIN.match(@source.byteslice(span))
          return unwritable(node, name, value) unless found && found[2] == value

          quoted = found.bytebegin(2) #: Integer
          start = span.begin + quoted
          start...(start + value.bytesize)
        end

        def self.plain(value) = value.as_string || value.as_integer || value.as_float || value.as_bool

        private def unwritable(node, name, value)
          shown = "#{name}=#{value.dump}"
          raise node.mistake("can't rewrite #{shown}, which isn't written as plain text between quotes on one line; write it as #{shown}")
        end

        private def parse
          Ferro::Kdl::KdlDocument.parse(@source)
        rescue Ferro::Kdl::KdlError => error
          # A parse can find several faults, and later ones can follow from
          # the first, so only the first is said.
          diagnostic = error.diagnostics.first
          raise Mistake.new("isn't valid KDL: #{diagnostic || error.message}", place: @whole)
        end

        private def top(node) = convert(node, @whole, @typed.fetch(node.name.value, NONE))

        private def only(node, property)
          place = @whole.inside(written(node))
          entries = Entries.new(place, NONE)
          node.entries.each { |entry| entries << entry if entry.name&.value == property }
          Node.new(name: node.name.value, place:, arguments: entries.arguments, properties: entries.properties, children: [],
            property_spans: entries.spans)
        end

        private def convert(node, holder, allowed)
          name = node.name.value
          place = holder.inside(written(node))
          entries = Entries.new(place, allowed)
          entries.untyped(node.ty)
          node.entries.each { |entry| entries << entry }
          # Only a node at the top of the file is allowed type annotations, so
          # its children are converted with none.
          Node.new(name:, place:, arguments: entries.arguments, properties: entries.properties,
            children: node.children&.nodes.to_a.map { |child| convert(child, place, NONE) }, property_spans: entries.spans)
        end

        private def written(node)
          # As the file has them, so that a search of the file finds the node.
          identifier = node.name
          name = on_one_line(identifier.span, identifier.value)
          argument = node.entries.find { |entry| entry.name.nil? }
          words = [name] #: Array[String?]
          words << on_one_line(argument.span, Text.plain(argument.value)) if argument
          # Folders of one repository are listed under one URL.
          words << path_of(node) if identifier.value == "plugin"
          words.compact.join(" ")
        end

        private def path_of(node)
          entry = node.entries.reverse_each.find { |each| each.name&.value == "path" }
          return unless entry

          key = entry.name #: Ferro::Kdl::KdlIdentifier
          text = @source.byteslice((key.span.begin)...(entry.span.end)).to_s
          text.match?(/\R/) ? "path=#{Text.plain(entry.value).to_s.dump}" : text
        end

        private def on_one_line(span, value)
          text = @source.byteslice(span).to_s
          text.match?(/\R/) ? value.to_s.dump : text
        end

        class Entries
          attr_reader :arguments, :properties, :spans

          def initialize(place, allowed)
            @place = place
            @allowed = allowed
            @arguments = []
            @properties = {}
            @spans = {}
          end

          def <<(entry)
            key = entry.name
            return argument(entry) unless key

            name = key.value
            @properties[name] = property(name, entry)
            @spans[name] = (key.span.end)...(entry.span.end)
          end

          def untyped(type)
            raise Mistake.new("has the type annotation (#{type.value}), which CrossLint doesn't read", place: @place) if type
          end

          private def argument(entry)
            untyped(entry.ty)
            @arguments << Text.plain(entry.value)
          end

          private def property(name, entry)
            value = Text.plain(entry.value)
            type = entry.ty
            return value unless type
            return Typed.new(type: type.value, value:) if @allowed.fetch(name, []).include?(type.value)

            untyped(type)
          end
        end
      end
    end
  end
end
