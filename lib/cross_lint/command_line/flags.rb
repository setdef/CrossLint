# frozen_string_literal: true

module CrossLint
  class CommandLine
    module Flags
      extend self

      def long(flag) = flag.long.fetch(0)

      def value(flag) = flag.arg&.name

      def default(flag) = flag.default.first

      def choices(flag) = flag.arg&.choices&.choices

      def usage(flag) = value(flag) ? "--#{long(flag)} <#{value(flag)}>" : "--#{long(flag)}"

      def of(declared)
        spellings = [("-#{declared.short}" if declared.short), "--#{declared.long}"].compact
        value = declared.value
        texts = { help: declared.help, help_long: declared.long_help }.compact
        flag = Ferro::UsageLib.spec_flag(*spellings, arg: (value && "<#{value}>"), **texts)
        flag.default = [declared.default] if declared.default
        arg = flag.arg
        choices = declared.choices
        if arg && choices
          arg = arg.dup
          arg.choices = Ferro::UsageLib::SpecChoices.new(choices)
          flag.arg = arg
        end
        flag
      end
    end
  end
end
