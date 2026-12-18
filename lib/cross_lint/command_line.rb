# frozen_string_literal: true

module CrossLint
  class CommandLine < Data.define(:spec, :path, :flags, :given, :help)
    class Error < StandardError; end

    HELP = Ferro::UsageLib.spec_flag("-h", "--help", help: "Print help", global: true)
    VERSION = Ferro::UsageLib.spec_flag("-V", "--version", help: "Print version", global: true)

    def self.built_in_flags(spec) = [HELP, VERSION].reject { |flag| spec.cmd.flags.any? { |declared| declared.long == flag.long } }

    def self.global_flags(spec) = spec.cmd.flags.select(&:global) + built_in_flags(spec)

    def self.shown(word) = word.match?(/\A[!-~]+\z/) ? word : word.dump

    def self.read(spec, argv, joining: nil) = Reading.new(spec, argv, joining:).line

    def value(long)
      value = flags[long]
      case value
      when String then value
      end
    end

    def given?(long) = given.include?(long)

    def start = value("project") || Dir.pwd

    def command
      path.reduce(spec.cmd) { |command, name| command.subcommands.fetch(name) }
    end
  end
end

# These reopen the class, so they load once the class is defined.
require_relative "command_line/flags"
require_relative "command_line/probe"
require_relative "command_line/joined"
require_relative "command_line/reading"
