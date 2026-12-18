# frozen_string_literal: true

module CrossLint
  class CommandLine
    module Flags
      extend self

      def of(declared)
        long = declared.long
        builder = Ferro::UsageLib::SpecFlag.builder.name(long).long(long).help(declared.help)
        short = declared.short
        builder = builder.short(short) if short
        long_help = declared.long_help
        builder = builder.help_long(long_help) if long_help
        default = declared.default
        builder = builder.default_value(default) if default
        value = declared.value
        builder = builder.arg(argument(value, declared.choices)) if value
        builder.build
      end

      private def argument(value, choices)
        argument = Ferro::UsageLib::SpecArg.from("<#{value}>")
        argument.choices = Ferro::UsageLib::SpecChoices.new(choices) if choices
        argument
      end
    end
  end
end
