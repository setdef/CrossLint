# frozen_string_literal: true

module CrossLint
  class CLI
    class ProjectPlugins
      def initialize(line, app)
        @line = line
        @app = app
      end

      def commands
        commands = PluginCommands.new(@line.spec)
        commands.resolve(@line.words, listing, -> { @app.call.built_in_commands }, helping: @line.asks_for_help?)
        commands
      end

      def named
        commands = self.commands
        found = listing
        words = @line.words
        return if found.is_a?(Core::Mistake) || found.unfetched.any? { |listed| listed.plugin_name == words.fetch(0) }

        commands.find(words, found.plugins)
      end

      def help
        found = listing
        if found.is_a?(Core::Mistake)
          return Help::Plugins.new(commands: [], notes: ["Not shown, because CrossLint couldn't read the project's plugins: #{found.text}"])
        end

        commands = found.plugins.flat_map { |plugin| plugin.manifest.commands.map { |command| [plugin.name, command] } } #: Array[[String, Core::CommandDeclaration]]
        notes = found.unfetched.map { |listed| "#{listed.plugin_name} isn't fetched yet, so its commands aren't shown; crosslint check fetches it" }
        Help::Plugins.new(commands:, notes:)
      end

      # Help never fails for a project that can't be read, so the mistake
      # is kept in place of the listing. The listing is read once, since
      # reading it writes debug output.
      private def listing
        @listing ||= begin
          @app.call.listing(@line.start)
        rescue Core::Mistake => mistake
          mistake
        end
      end
    end
  end
end
