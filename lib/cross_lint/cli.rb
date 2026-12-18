# frozen_string_literal: true

require_relative "cli/console"
require_relative "cli/project_plugins"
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

    private def stop(name)
      # Says so before anything the signal unwinds ends a helper or removes a file.
      say_stopping(name)
      raise((name == "INT") ? Interrupt.new : SignalException.new(name))
    end

    private def say_stopping(name)
      @console.say("stopping on SIG#{name}")
      nil
    rescue
      # The signal can come in the middle of a write to standard error, or
      # after whatever reads it has gone; CrossLint stops all the same.
      nil
    end

    private def run_command_line
      spec = @spec || UsageSpec.shipped
      plugins = ProjectPlugins.new(spec, -> { application(spec) })
      run_line(CommandLine.read(spec, @argv, joining: plugins), spec)
    rescue CommandLine::Error => error
      say(error.message)
    rescue Core::Mistake => mistake
      mistake.all.map { |each| say(each.text) }.max
    rescue StandardError, ScriptError => error
      bug(error)
    end

    private def run_line(line, spec)
      help = line.help
      return show(help) if help
      return version(spec) if line.flags.key?("version")

      command = line.command
      # A line that stops at a command with commands under it, the program
      # alone or a plugin's name alone, asks what is there.
      return show(Ferro::UsageLib::Docs::Cli.render_help(_ = line.spec, _ = command, false)) unless command.subcommands.empty?

      app = application(spec)
      name = line.path.first
      # A plugin's command can have the name of one of CrossLint's, as
      # debt update does, so the first word tells them apart.
      return CheckCommand.new(line, app, @console).plugin unless spec.cmd.subcommands.key?(name)

      case name
      when "check" then CheckCommand.new(line, app, @console).call
      when "update" then UpdateCommand.new(line, app, @console).call
      when "init" then InitCommand.new(line, app, @console).call
      else say("#{spec.bin} #{name} doesn't work yet")
      end
    end

    private def show(text)
      @console.write(text)
      0
    end

    private def version(spec)
      stamp = @stamp || Stamp.load
      # RUBY_DESCRIPTION is what `ruby --version` prints for the Ruby that
      # runs CrossLint, which in an archive is the Ruby the archive carries.
      @console.write([*stamp.lines(spec.bin, spec.version.to_s), RUBY_DESCRIPTION].map { |line| "#{line}\n" }.join)
      0
    end

    private def application(spec) = @app ||= App.new(err: @console.err, debug: @console.debug?, spec:)

    private def say(message)
      # Each line CrossLint prints about itself begins with its prefix.
      message.each_line(chomp: true) { |line| @console.say(line) }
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
