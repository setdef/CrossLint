# frozen_string_literal: true

module CrossLint
  class Help
    module Layout
      extend self

      def section(heading, rows)
        return if rows.empty?

        width = rows.map { |name, _| name.size }.max
        entries = rows.map do |name, descriptions|
          first, *rest = descriptions.flat_map { |description| wrap(description, " " * (width + 4)) }
          ["  #{name.ljust(width)}  #{first.to_s.lstrip}".rstrip, *rest].join("\n")
        end
        "#{heading}:\n#{entries.map { |entry| "#{entry}\n" }.join}"
      end

      def block(text) = "#{wrap(text, '').join("\n")}\n"

      def wrap(text, indent)
        # Greedy: each word goes on the line it fits on, or starts the next.
        text.split("\n").flat_map do |line|
          line.split.each_with_object([+""]) do |word, lines|
            if lines.last.empty?
              lines.last << word
            elsif indent.size + lines.last.size + 1 + word.size <= WIDTH
              lines.last << " " << word
            else
              lines << word
            end
          end
        end.map { |line| (indent + line).rstrip }
      end
    end
  end
end
