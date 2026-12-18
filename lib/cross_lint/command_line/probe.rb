# frozen_string_literal: true

module CrossLint
  class CommandLine
    class Probe
      class Found < Data.define(:project, :words, :helping)
        NONE = new(project: nil, words: [], helping: false)
      end

      def initialize(spec)
        probe = spec.dup
        root = probe.cmd.dup
        root.subcommands = {}
        root.args = [Ferro::UsageLib::SpecArg.from("[word]...")]
        # Every word the spec doesn't know, a plugin's flag among them, goes
        # to the words in place of stopping the reading.
        root.unknown_flags = Ferro::UsageLib::UnknownFlags::Value
        probe.cmd = root
        @spec = probe
      end

      def read(argv)
        output = Ferro::UsageLib::Parser.new(_ = @spec).explain([@spec.bin, *argv]) #: UsageSpec::_Output
        project = output.flags.find { |flag, _| flag.name == "project" }&.last
        words = output.tokens.select { |token| token.roles.any?(Ferro::UsageLib::Parse::TokenRole::Arg) }.map(&:word)
        Found.new(project: project&.to_s, words:, helping: output.errors.any?(Ferro::UsageLib::Error::UsageErr::Help))
      rescue Ferro::UsageLib::Miette::Error
        # The reading by the joined spec says what is wrong with the line.
        Found::NONE
      end
    end
  end
end
