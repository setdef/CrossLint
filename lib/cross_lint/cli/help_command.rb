# frozen_string_literal: true

module CrossLint
  class CLI
    class HelpCommand
      def initialize(line, plugins, console)
        @line = line
        @plugins = plugins
        @console = console
      end

      # Only the program's help reads the project, for its plugins'
      # commands.
      def program(command)
        spec = @line.spec
        show(command ? Help.new(spec).render(command) : Help.new(spec, plugins: @plugins.help).render)
      end

      def short = show(Help.new(@line.spec).short)

      def plugin
        named = @plugins.named
        return program(nil) unless named

        plugin, command = named
        name = plugin.name
        help = Help.new(@line.spec)
        show(command ? help.plugin_command(name, command) : help.plugin(name, plugin.manifest.commands))
      end

      private def show(text)
        @console.write(text)
        0
      end
    end
  end
end
