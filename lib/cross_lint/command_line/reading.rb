# frozen_string_literal: true

module CrossLint
  class CommandLine
    class Reading
      def initialize(spec, argv, joining: nil)
        @spec = spec
        @argv = argv
        @joining = joining
      end

      def line
        spec = joined
        output = Ferro::UsageLib::Parser.new(_ = spec).explain([spec.bin, *@argv]) #: UsageSpec::_Output
        errors = output.errors
        help = errors.find { |error| error.is_a?(Ferro::UsageLib::Error::UsageErr::Help) }
        raise Error, errors.map(&:message).join("\n") unless help || errors.empty?

        CommandLine.new(spec:, path: output.cmds.drop(1).map(&:name).freeze, flags: values(output).freeze, given: given(output).freeze, help: help&.message)
      rescue Ferro::UsageLib::Miette::Error => error
        raise Error, error.message
      end

      private def joined
        joining = @joining
        joining ? joining.call(Probe.new(@spec).read(@argv)) : @spec
      end

      private def values(output)
        # A flag that takes no value is in the output only when it is
        # given, since none of CrossLint's can be turned off.
        output.flags.to_h do |flag, value|
          [flag.name, (value in Ferro::UsageLib::Parse::ParseValue::String[text]) ? text : true]
        end
      end

      private def given(output)
        defaulted = output.flag_origins.keys.map(&:name)
        output.flags.keys.map(&:name) - defaulted
      end
    end
  end
end
