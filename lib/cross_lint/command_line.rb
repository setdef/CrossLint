# frozen_string_literal: true

module CrossLint
  class CommandLine < Data.define(:spec, :action, :command, :topic, :words, :flags, :given)
    class Error < StandardError; end

    HELP = UsageSpec::Flag.new(short: "h", long: "help", value: nil, help: "Print help", long_help: nil,
      choices: nil, default: nil, global: true)
    VERSION = UsageSpec::Flag.new(short: "V", long: "version", value: nil, help: "Print version", long_help: nil,
      choices: nil, default: nil, global: true)

    def self.built_in_flags(spec) = [HELP, VERSION].reject { |flag| spec.flags.any? { |declared| declared.long == flag.long } }

    def self.global_flags(spec) = spec.global_flags + built_in_flags(spec)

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

# The reading reopens the class, so it loads once the class is defined.
require_relative "command_line/reading"
