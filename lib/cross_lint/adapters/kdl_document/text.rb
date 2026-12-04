# frozen_string_literal: true

require "ferro/kdl"

module CrossLint
  module Adapters
    class KDLDocument
      class Text
        # A string's text between its quotes, when it is all a property's
        # value has after its name and `=`.
        PLAIN = /\A[^"#]*(#*)"([^"\n\r]*)"\1\z/

        NONE = {} #: Hash[String, Array[String]]
        NONE.freeze

        attr_reader :nodes

        def initialize(source, file, typed)
          @source = source
          @file = file
          @places = Places.new(source, file)
          @nodes = parse.nodes.map { |node| convert(node, typed.fetch(node.name.value, NONE)) }
        end

        def plain_string(node, name)
          span = node.property_spans.fetch(name)
          value = node.properties.fetch(name)
          found = PLAIN.match(@source.byteslice(span))
          return unwritable(name, value, span) unless found && found[2] == value

          quoted = found.bytebegin(2) #: Integer
          start = span.begin + quoted
          start...(start + value.bytesize)
        end

        # A KDL value as Ruby's: a String, an Integer, a Float, true, false, or nil.
        def self.plain(value) = value.as_string || value.as_integer || value.as_float || value.as_bool

        private def unwritable(name, value, span)
          shown = "#{name}=#{value.dump}"
          raise Core::Mistake.new("can't rewrite #{shown}, which isn't written as plain text between quotes on one line; write it as #{shown}",
            place: @places.at(span.begin))
        end

        # A parse can find several faults, and a mistake has one place, so
        # the first is the one reported.
        private def parse
          Ferro::Kdl::KdlDocument.parse(@source)
        rescue Ferro::Kdl::KdlError => error
          diagnostic = error.diagnostics.first
          raise Core::Mistake.new("isn't valid KDL: #{diagnostic || error.message}",
            place: diagnostic ? @places.at(diagnostic.span.begin) : Core::Place.new(file: @file))
        end

        # Only a node at the top of the file is allowed type annotations, so
        # its children are converted with none.
        private def convert(node, allowed)
          identifier = node.name
          name = identifier.value
          place = @places.at(identifier.span.begin)
          entries = Entries.new(name, place, allowed)
          entries.untyped(node.ty)
          node.entries.each { |entry| entries << entry }
          Node.new(name:, place:, arguments: entries.arguments, properties: entries.properties,
            children: node.children&.nodes.to_a.map { |child| convert(child, NONE) }, property_spans: entries.spans)
        end

        # ferro-kdl gives where each part of a document is as byte offsets,
        # and a place names a line, so the starts of the lines are found once
        # for each document.
        class Places
          # Where a line ends, as KDL says.
          NEWLINE = /\r\n|[\n\r\u0085\u000B\u000C\u2028\u2029]/

          def initialize(source, file)
            @file = file
            @starts = [0]
            source.scan(NEWLINE) do
              ending = Regexp.last_match #: MatchData
              start = ending.byteend(0) #: Integer
              @starts << start
            end
          end

          def at(offset) = Core::Place.new(file: @file, line: @starts.bsearch_index { |start| start > offset } || @starts.size)
        end

        # A node's entries, read one at a time into its arguments and its
        # properties as plain Ruby values, with where each property's value
        # is written.
        class Entries
          attr_reader :arguments, :properties, :spans

          def initialize(node, place, allowed)
            @node = node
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

          # Raises the mistake for the type annotation `type`, if there is one.
          def untyped(type)
            raise Core::Mistake.new("#{@node} has the type annotation (#{type.value}), which CrossLint doesn't read", place: @place) if type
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
