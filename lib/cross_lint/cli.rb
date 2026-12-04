# frozen_string_literal: true

require_relative "cli/console"
require_relative "cli/project_plugins"
require_relative "cli/help_command"
require_relative "cli/check_command"
require_relative "cli/init_command"
require_relative "cli/update_command"

module CrossLint
  class CLI
    PREFIX = "crosslint: "

    FORUM = "https://forum.setdef.com/c/crosslint"

    SIGNALS = %w[INT TERM].freeze

    BY_STATUS = -> (signal) { 128 + signal.signo }

    # Ruby ends a process that a SignalException reaches by the signal,
    # once its ensure clauses and at_exit hooks have run: it puts back the
    # signal's default action and sends the signal to itself. It prints a
    # trace for an Interrupt, and for a plain SignalException nothing.
    BY_SIGNAL = -> (signal) { raise SignalException, signal.signo }

    # A table, not a branch, since each system ends only its own way.
    ENDING = { true => BY_STATUS, false => BY_SIGNAL }.fetch(Adapters::ProcessHelpers::WINDOWS)

    def initialize(argv, out:, err:, env:, spec: nil, app: nil, stamp: nil, ending: ENDING)
      @argv = argv
      @console = Console.new(out:, err:, env:, debug: argv.include?("--debug") || !env.fetch("DEBUG", "").empty?)
      @spec = spec
      @app = app
      @stamp = stamp
      @ending = ending
    end

    def run
      handlers = SIGNALS.to_h { |name| [name, Signal.trap(name) { stop(name) }] }
      begin
        run_command_line
      rescue SignalException => signal
        @ending.call(signal)
      ensure
        handlers.each { |name, handler| Signal.trap(name, handler) }
      end
    end

    # Says so at once, before anything the signal unwinds ends a helper or
    # removes a file, and then unwinds as Ruby's default handler does.
    private def stop(name)
      say_stopping(name)
      raise((name == "INT") ? Interrupt.new : SignalException.new(name))
    end

    # The signal can come in the middle of a write to standard error, or
    # after whatever reads it has gone, so the line may not make it out;
    # CrossLint stops all the same.
    private def say_stopping(name)
      @console.say("stopping on SIG#{name}")
      nil
    rescue
      nil
    end

    private def run_command_line
      spec = @spec || UsageSpec.shipped
      line = CommandLine.new(spec, @argv, plugin_flags: -> (words, project) { declared_flags(spec, words, project) })
      return version(spec) if line.action == :version

      run_line(line)
    rescue CommandLine::Error => error
      say(error.message)
    rescue Core::Mistakes => mistakes
      mistakes.all.map { |mistake| say(mistake.text) }.max
    rescue Core::Mistake => mistake
      say(mistake.text)
    rescue StandardError, ScriptError => error
      bug(error)
    end

    # Words come with no command of CrossLint's but help. A plugin's name
    # alone, as in crosslint debt, asks what the plugin has.
    private def run_line(line)
      spec = line.spec
      console = @console
      plugins = ProjectPlugins.new(line, -> { application(spec) })
      help = HelpCommand.new(line, plugins, console)
      command = line.command
      running = line.action == :run
      words = line.words
      unless words.empty?
        return help.plugin if !running || command || words.size == 1

        return CheckCommand.new(line, application(spec), console).plugin(plugins)
      end
      return help.program(command) unless running
      return help.short unless command

      name = command.name
      case name
      when "check" then CheckCommand.new(line, application(spec), console).call
      when "update" then UpdateCommand.new(line, application(spec), console).call
      when "init" then InitCommand.new(line, application(spec), console).call
      when "help" then help.program(line.topic)
      else say("#{spec.bin} #{name} doesn't work yet")
      end
    end

    # RUBY_DESCRIPTION is what `ruby --version` prints for the Ruby that
    # runs CrossLint, which in an archive is the Ruby the archive carries.
    private def version(spec)
      stamp = @stamp || Stamp.load
      @console.write([*stamp.lines(spec.bin, spec.version), RUBY_DESCRIPTION].map { |line| "#{line}\n" }.join)
      0
    end

    # The flags that the command of a plugin the project lists declares, or
    # none when no plugin or command of the words is listed: the line then
    # stops at the flag as one CrossLint doesn't have. A project, or a
    # plugin's manifest, that can't be read stops it with that mistake.
    private def declared_flags(spec, words, project)
      found = application(spec).listing(project || Dir.pwd)
      plugin = found.plugins.find { |listed| listed.name == words.fetch(0) }
      command = plugin&.manifest&.commands&.find { |declared| declared.name == words.fetch(1) }
      command ? command.flags : []
    end

    private def application(spec) = @app ||= App.new(err: @console.err, debug: @console.debug?, spec:)

    private def say(message)
      @console.say(message)
      2
    end

    private def bug(error)
      say("stopped on a bug in CrossLint: #{error.class}: #{error}")
      say("please report it at #{FORUM}, with the command you ran and what crosslint --version prints")
      return say("run it again with --debug to see where it stopped") unless @console.debug?

      error.backtrace.to_a.each { |line| say("  from #{line}") }
      2
    end
  end
end
