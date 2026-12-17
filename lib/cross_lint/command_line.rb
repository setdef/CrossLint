# frozen_string_literal: true

module CrossLint
  class CommandLine < Data.define(:spec, :action, :command, :topic, :words, :flags, :given)
    class Error < StandardError; end

    HELP = Ferro::UsageLib.spec_flag("-h", "--help", help: "Print help", global: true)
    VERSION = Ferro::UsageLib.spec_flag("-V", "--version", help: "Print version", global: true)

    def self.built_in_flags(spec) = [HELP, VERSION].reject { |flag| spec.cmd.flags.any? { |declared| declared.long == flag.long } }

    def self.global_flags(spec) = spec.cmd.flags.select(&:global) + built_in_flags(spec)

    def self.shown(word) = word.match?(/\A[!-~]+\z/) ? word : word.dump

    def self.read(spec, argv, plugin_flags: nil) = Reading.new(spec, argv, plugin_flags:).line

    def value(long)
      value = flags[long]
      case value
      when String then value
      end
    end

    def given?(long) = given.include?(long)

    def start = value("project") || Dir.pwd

    def asks_for_help? = action == :help || command&.name == "help"
  end
end

# These reopen the class, so they load once the class is defined.
require_relative "command_line/flags"
require_relative "command_line/reading"
