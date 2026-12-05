# frozen_string_literal: true

require_relative "adapters/kdl_document"
require_relative "usage_spec/line"

module CrossLint
  class UsageSpec
    PATH = File.expand_path("../../crosslint.usage.kdl", File.dirname(__FILE__))

    FILE = File.basename(PATH)

    class Error < StandardError; end

    class Flag < Data.define(:short, :long, :value, :help, :long_help, :choices, :default, :global)
      SETTINGS = %w[choices default long_help].freeze

      def self.read(line)
        words = line.argument
        properties = line.properties(%w[effect global help])
        short, long, value = UsageSpec.flag_names(words)
        choices_line, default_line, long_help_line = line.children(SETTINGS).values.map(&:last)
        long_help = long_help_line&.text
        choices = choices_line&.only
        default = default_line&.text
        new(short:, long:, value:, help: line.help(properties), long_help:, choices:, default:, global: properties.fetch("global", false))
      end

      def usage = value ? "--#{long} <#{value}>" : "--#{long}"
    end

    class Argument < Data.define(:name, :help)
      def self.read(line)
        written = line.argument
        properties = line.properties(%w[help])
        line.no_children
        name = written[/\A\[([a-z][a-z0-9-]*)\]\z/, 1]
        raise Error, "arg #{written.dump} is not written as [name], the only form CrossLint reads" unless name

        new(name:, help: line.help(properties))
      end
    end

    class Command < Data.define(:name, :help, :long_help, :arguments, :flags, :examples)
      CHILDREN = %w[long_help arg flag example].freeze

      def self.read(line)
        name = line.argument
        properties = line.properties(%w[effect help])
        named = line.children(CHILDREN)
        new(name:, help: line.help(properties), long_help: named.fetch("long_help").map(&:text).last,
          arguments: named.fetch("arg").map { |child| Argument.read(child) }, flags: named.fetch("flag").map { |child| Flag.read(child) },
          examples: named.fetch("example").map { |child| Example.read(child) })
      end
    end

    class Example < Data.define(:code, :header, :help)
      def self.read(line)
        code = line.argument
        properties = line.properties(%w[header help])
        line.no_children
        new(code:, header: properties["header"], help: properties["help"])
      end
    end

    class ExitCode < Data.define(:code, :meaning)
      def self.read(line)
        code, meaning = line.only(2)
        new(code:, meaning:)
      end
    end

    TEXTS = %w[min_usage_version name bin version author license repository about long_about after_long_help].freeze

    REQUIRED = %w[name bin version about].freeze

    attr_reader(*TEXTS.map(&:to_sym), :flags, :commands, :examples, :exit_codes)

    def self.load(path = PATH) = new(Adapters::KDLDocument.source(path))

    def self.shipped = @shipped ||= load

    # The short name, long name, and value of a flag written as -n --name
    # <value>. A flag that is written wrong goes to `failing` with what is
    # wrong, which raises Error unless it is given another way to stop; it
    # must raise.
    def self.flag_names(words, failing: -> (message) { raise Error, message })
      names = words.split.to_h do |word|
        case word
        when /\A-([A-Za-z0-9])\z/ then [:short, $1]
        when /\A--([a-z0-9][a-z0-9-]*)\z/ then [:long, $1]
        when /\A<([a-z][a-z0-9_-]*)>\z/ then [:value, $1]
        else failing.call("flag #{words.dump} has #{word.dump}, which CrossLint doesn't read")
        end
      end
      long = names.fetch(:long) { failing.call("flag #{words.dump} has no long name") }

      [names[:short], long, names[:value]]
    end

    def initialize(source)
      @flags = []
      @commands = []
      @examples = []
      @exit_codes = []
      Adapters::KDLDocument.new(source, FILE).nodes.each { |node| read_top(Line.new(node)) }
      missing = REQUIRED.find { |name| instance_variable_get(:"@#{name}").nil? }
      raise Error, "the spec has no #{missing}, which the help shows" if missing
    end

    def global_flags = flags.select(&:global)

    private def read_top(line)
      name = line.name
      return instance_variable_set(:"@#{name}", line.text) if TEXTS.include?(name)

      case name
      when "unknown_flags" then read_unknown_flags(line)
      when "flag" then @flags << Flag.read(line)
      when "cmd" then @commands << Command.read(line)
      when "example" then @examples << Example.read(line)
      when "exit_code" then @exit_codes << ExitCode.read(line)
      else line.refuse
      end
    end

    # CrossLint stops at an unknown flag, as "error" means, and can do
    # nothing else.
    private def read_unknown_flags(line)
      setting = line.text
      raise Error, "unknown_flags is #{setting.dump}, and CrossLint only stops at an unknown flag" unless setting == "error"
    end
  end
end
