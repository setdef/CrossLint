# frozen_string_literal: true

require_relative "help/layout"

module CrossLint
  class Help
    WIDTH = 100

    class Plugins < Data.define(:commands, :notes)
      def self.none = new(commands: [], notes: [])
    end

    def initialize(spec, plugins: Plugins.none)
      @spec = spec
      @plugins = plugins
    end

    def render(command = nil)
      sections = command ? command_sections(command) : program_sections
      sections.compact.join("\n")
    end

    def plugin(name, commands)
      [
        Layout.block("The commands of the #{name} plugin"),
        "Usage: #{@spec.bin} #{name} COMMAND [FLAGS]\n",
        Layout.section("Commands", commands.map { |command| [command.name, [command.help]] }),
        global_flags,
      ].join("\n")
    end

    def plugin_command(name, command)
      [
        Layout.block(command.help),
        "Usage: #{@spec.bin} #{name} #{command.name} [FLAGS]\n",
        Layout.section("Flags", flag_rows(command.flags)),
        global_flags,
      ].compact.join("\n")
    end

    def short
      [
        Layout.block(@spec.about),
        examples(@spec.examples.first(2)),
        "Run #{@spec.bin} --help to list every command.\n",
      ].join("\n")
    end

    private def program_sections
      after = @spec.after_long_help
      [
        "#{@spec.name} #{@spec.version}\n",
        Layout.block(@spec.long_about || @spec.about),
        "Usage: #{@spec.bin} [FLAGS] [SUBCOMMAND]\n",
        Layout.section("Commands", @spec.commands.map { |command| [command.name, [command.help]] }),
        plugin_commands,
        Layout.section("Flags", flag_rows(@spec.flags + CommandLine.built_in_flags(@spec))),
        examples(@spec.examples),
        exit_codes,
        after && Layout.block(after),
      ]
    end

    # The commands the project's plugins add, and a line for each thing
    # that keeps one from showing, in a section after CrossLint's commands.
    private def plugin_commands
      rows = @plugins.commands.map { |plugin, command| ["#{plugin} #{command.name}", [command.help]] } #: Array[[String, Array[String]]]
      notes = @plugins.notes
      return if rows.empty? && notes.empty?

      lines = notes.flat_map { |note| Layout.wrap(note, "  ") }.map { |line| "#{line}\n" }
      (Layout.section("Plugin commands", rows) || "Plugin commands:\n") + lines.join
    end

    private def command_sections(command)
      arguments = command.arguments.map { |argument| ["[#{argument.name}]", [argument.help]] } #: Array[[String, Array[String]]]
      [
        Layout.block(command.long_help || command.help),
        "Usage: #{[@spec.bin, command.name, '[FLAGS]', *arguments.map(&:first)].join(' ')}\n",
        Layout.section("Arguments", arguments),
        Layout.section("Flags", flag_rows(command.flags)),
        global_flags,
        examples(command.examples),
        exit_codes,
      ]
    end

    private def global_flags = Layout.section("Global flags", flag_rows(CommandLine.global_flags(@spec)))

    private def flag_rows(flags)
      flags.map do |flag|
        names = [flag.short ? "-#{flag.short}," : "   ", "--#{flag.long}"]
        value = flag.value
        names << "<#{value}>" if value
        [names.join(" "), descriptions(flag)]
      end
    end

    private def descriptions(flag)
      lines = [flag.long_help || flag.help]
      choices = flag.choices
      lines << "Choices: #{choices.join(', ')}" if choices
      default = flag.default
      lines << "Default: #{default}" if default
      lines
    end

    private def exit_codes
      Layout.section("Exit status", @spec.exit_codes.map { |exit_code| [exit_code.code.to_s, [exit_code.meaning]] })
    end

    private def examples(examples)
      return if examples.empty?

      entries = examples.map do |example|
        header = example.header
        [header && "  #{header}:", *Layout.wrap(example.help.to_s, "    "), "    $ #{example.code}"].compact.join("\n")
      end
      "Examples:\n#{entries.join("\n\n")}\n"
    end
  end
end
