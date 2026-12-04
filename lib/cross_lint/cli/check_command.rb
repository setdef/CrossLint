# frozen_string_literal: true

module CrossLint
  class CLI
    class CheckCommand
      WARNINGS = { "all" => :all, "none" => :none, "error" => :error }.freeze

      def initialize(line, app, console)
        @line = line
        @app = app
        @console = console
      end

      def call = check(@app.load_project(@line.start))

      # A project that lists no such plugin is refused before any check
      # runs: only a word that names a shared plugin not fetched yet
      # fetches it, and a project that can't be read raises its own
      # mistake as it loads.
      def plugin(plugins)
        commands = plugins.commands
        line = @line
        project = @app.load_project(line.start)
        plugin, command = commands.find(line.words, project.plugins)
        # Two words or more name a command, which find has found.
        named = command #: Core::CommandDeclaration
        check(project, [plugin.name, named.name], line.flags.slice(*named.flags.map(&:long)))
      end

      # A plugin's command has flags of its own, which may be named as
      # check's are, so only a check reads check's.
      private def check(project, command = nil, flags = {})
        line = @line
        console = @console
        own = -> (long) { command.nil? && line.flags.key?(long) }
        report = @app.report(out: console.out, err: console.err, json: own.call("json"), color: color?, debug: console.debug?)
        # Steep reads a lambda's one argument, an array of pairs, as one pair,
        # so the argument goes untyped.
        result = @app.check_project(project, warnings: (warnings unless command), verbosity:, all: own.call("all"), command:, flags:,
          started: -> (kinds) { report.start(_ = kinds) })
        report.write(result)
        return 2 unless result.faults.empty?

        result.failed ? 1 : 0
      end

      private def warnings
        line = @line
        given = line.value("warnings") if line.given?("warnings")
        WARNINGS.fetch(given) if given
      end

      private def verbosity
        flags = @line.flags
        (:silent if flags.key?("silent")) || (:quiet if flags.key?("quiet")) #: (:quiet | :silent)?
      end

      private def color? = !@line.flags.key?("no-color") && @console.color?
    end
  end
end
