# frozen_string_literal: true

module CrossLint
  class CommandLine
    module Joined
      extend self

      def spec(spec, plugins: [], placeholders: {}, note: nil)
        joined = spec.dup
        root = joined.cmd.dup
        subcommands = root.subcommands.dup
        plugins.each { |name, commands| subcommands[name] = plugin(name, commands) }
        placeholders.each { |name, help| subcommands[name] = placeholder(name, help) }
        root.subcommands = subcommands
        joined.cmd = root
        if note
          joined.after_help = [note, joined.after_help].compact.join("\n\n")
          joined.after_help_long = [note, joined.after_help_long].compact.join("\n\n")
        end
        joined.restamp
        joined
      end

      private def plugin(name, commands)
        subcommands = commands.map do |command|
          Ferro::UsageLib::SpecCommand.builder.name(command.name).help(command.help).flags(_ = command.flags.map { |flag| Flags.of(flag) }).build
        end
        Ferro::UsageLib::SpecCommand.builder.name(name).help("The commands of the #{name} plugin").subcommands(subcommands).build
      end

      private def placeholder(name, help)
        command = Ferro::UsageLib::SpecCommand.builder.name(name).help(help).arg(Ferro::UsageLib::SpecArg.from("[word]...")).build
        command.unknown_flags = Ferro::UsageLib::UnknownFlags::Value
        command
      end
    end
  end
end
