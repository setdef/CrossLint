# frozen_string_literal: true

module CrossLint
  class CLI
    class ProjectPlugins
      # usage-lib's command that prints the help of the commands after it.
      HELP = "help"

      def initialize(spec, app)
        @spec = spec
        @app = app
      end

      def call(found)
        words = found.words
        helping = found.helping || words.first == HELP
        words = words.drop(1) if words.first == HELP
        word = words.first
        # The project is read only for a word that is none of CrossLint's
        # commands, or for the help that lists every command.
        return @spec if word ? @spec.cmd.subcommands.key?(word) : !helping

        start = found.project || Dir.pwd
        listing = listing(start)
        PluginCommands.new(@spec).resolve(words, listing, -> { @app.call.built_in_commands }, helping:) if word
        return unreadable(listing, word) if listing.is_a?(Core::Mistake)

        plugins = listing.plugins
        unfetched = listing.unfetched.map { |listed| Core::SharedPlugin.plugin_name(listed.name).to_s }
        # Only a word that names a shared plugin not fetched yet fetches it,
        # and help never fetches.
        plugins, unfetched = [@app.call.load_project(start).plugins, []] if !helping && unfetched.include?(word)
        joined(plugins, unfetched)
      end

      private def joined(plugins, unfetched)
        commands = plugins.reject { |plugin| plugin.manifest.commands.empty? }.map { |plugin| [plugin.name, plugin.manifest.commands] } #: Array[[String, Array[Core::CommandDeclaration]]]
        placeholders = unfetched.to_h { |name| [name, "#{name} isn't fetched yet, so its commands aren't shown; #{@spec.bin} check fetches it"] }
        CommandLine::Joined.spec(@spec, plugins: commands, placeholders:)
      end

      private def unreadable(mistake, word)
        note = "Plugin commands aren't shown, because CrossLint couldn't read the project's plugins: #{mistake.text}"
        # Help never fails, so a word that may name a plugin explains why its commands aren't there.
        CommandLine::Joined.spec(@spec, placeholders: word ? { word => note } : {}, note:)
      end

      private def listing(start)
        @app.call.listing(start)
      rescue Core::Mistake => mistake
        mistake
      end
    end
  end
end
