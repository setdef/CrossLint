# frozen_string_literal: true

require "json"
require "rbconfig"
require "timeout"
require_relative "../core"
require_relative "process_group"
require_relative "job_object"
require_relative "helper_environment"

module CrossLint
  module Adapters
    class ProcessHelpers
      TIME_LIMIT = 60

      STOP_LIMIT = 2

      WINDOWS = RbConfig::CONFIG.fetch("host_os").match?(/mswin|mingw/)

      # A table, not a branch, since each system runs only its own.
      TREE = { true => JobObject, false => ProcessGroup }.fetch(WINDOWS)

      attr_reader :time_limit, :stop_limit

      def initialize(debug: nil, time_limit: TIME_LIMIT, stop_limit: STOP_LIMIT, env: ENV, tree: TREE)
        @tree_class = tree
        @debug = debug
        @time_limit = time_limit
        @stop_limit = stop_limit
        @environment = HelperEnvironment.new(env)
      end

      def start(root, plugins)
        commands = plugins.flat_map do |plugin|
          plugin.manifest.helpers.map do |helper|
            [[plugin.name, helper.name], command(plugin, helper)] #: [[String, String], Array[String]]
          end
        end
        Running.new(root, commands.to_h, debug: @debug, time_limit: @time_limit, stop_limit: @stop_limit, tree: @tree_class,
          environment: @environment.changes)
      end

      # On Windows, node is node.exe or node.cmd, and a file with no
      # extension beside them, such as a shim for MSYS2's shell, is no
      # program Windows can start, so PATHEXT's extensions come first;
      # elsewhere PATHEXT is unset. An empty entry of the PATH, which
      # shells take for the current folder, is skipped, so that a
      # project's own files never stand in for a command.
      def find(command)
        extensions = @environment.fetch("PATHEXT", "").split(";").reject(&:empty?) + [""]
        @environment.fetch("PATH", "").split(File::PATH_SEPARATOR).reject(&:empty?).each do |folder|
          extensions.each do |extension|
            candidate = File.expand_path(command + extension, folder)
            return candidate if File.file?(candidate) && File.executable?(candidate)
          end
        end
        nil
      end

      private def command(plugin, helper)
        program = find(helper.command) || raise(helper.missing_command(plugin))
        file = File.expand_path(helper.file, plugin.folder)
        raise Core::Mistake.new("no file #{helper.file.dump} in the plugin's folder", place: helper.place) unless File.file?(file)

        [program, *helper.arguments, file]
      end

      class Running
        def initialize(root, commands, debug:, time_limit:, stop_limit:, tree:, environment:)
          @environment = environment
          @tree_class = tree
          @root = root
          @commands = commands
          @debug = debug
          @time_limit = time_limit
          @stop_limit = stop_limit
          @processes = {}
        end

        def call(plugin, name, input)
          key = [plugin.name, name] #: [String, String]
          process = @processes[key] ||= HelperProcess.new(name, @commands.fetch(key), root: @root, debug: @debug, label: key.join("/"), time_limit: @time_limit,
            stop_limit: @stop_limit, tree: @tree_class, environment: @environment)
          process.call(input)
        end

        # Each helper ends in a thread of its own, so that the waits for
        # several helpers overlap. A signal, such as Ctrl-C or SIGTERM, ends
        # every tree at once.
        def stop
          @processes.each_value.map { |process| Thread.new { process.stop } }.each(&:join)
        rescue SignalException
          kill
          raise
        end

        def kill = @processes.each_value(&:kill)
      end

      class HelperProcess
        def initialize(name, command, root:, debug:, label:, time_limit:, stop_limit:, tree:, environment:)
          @name = name
          @time_limit = time_limit
          @stop_limit = stop_limit
          @tree_class = tree
          @stdin, @stdout, stderr, @wait = @tree_class.popen3(command, root, environment)
          # Before the first request, so that every process the helper
          # starts to answer one is in the tree.
          @tree = contain(stderr)
          # A binary string, which JSON reads as UTF-8 whatever the
          # locale's encoding.
          @stdout.binmode
          @written = +""
          @reader = Thread.new do
            stderr.each_line do |line|
              @written << line
              debug&.write("helper") { "#{label} wrote to standard error: #{line.chomp}" }
            rescue IOError, SystemCallError
              # CrossLint's own standard error is closed or broken: the
              # line is lost, and the helper's standard error is still read.
            end
          end
        end

        def call(input)
          line = exchange(input)
          line ? parse(line) : fail_after_exit
        end

        def stop
          @tree_class.close_input(@stdin)
          @wait.join(@stop_limit)
          finish
        end

        # Nothing is left to read after the tree is killed, and a signal
        # means CrossLint is ending.
        def kill
          @killed = true
          @tree.kill
        end

        # The tree the helper is in. A helper that can't be put in one is
        # ended, since CrossLint couldn't end what it starts, and is a
        # fault.
        private def contain(stderr)
          @tree_class.new(@wait.pid)
        rescue Core::PluginError => error
          begin
            Process.kill("KILL", @wait.pid)
          rescue Errno::ESRCH
            # It has exited already.
          end
          @wait.join
          [@stdin, @stdout, stderr].each(&:close)
          raise Core::PluginError, "called helper #{@name}, which #{error}, so CrossLint ended it"
        end

        private def exchange(input)
          # The write too, since a helper that reads nothing fills the pipe.
          Timeout.timeout(@time_limit) do
            @stdin.write("#{JSON.generate(input)}\n")
            @stdout.gets
          end
        rescue Errno::EPIPE, Errno::EINVAL
          # The helper has exited, so there is no answer.
        rescue Timeout::Error
          fail!("didn't answer within #{@time_limit} seconds, so CrossLint ended it and everything it started")
        end

        private def parse(line)
          JSON.parse(line)
        rescue JSON::ParserError
          fail!("answered with a line that isn't JSON: #{format('%.80s', line.chomp).dump}")
        end

        # Ends what the helper left running, and the helper itself if it
        # is still running, and returns how it ended and what it wrote to
        # standard error.
        private def finish
          @tree.kill
          status = @wait.value
          # A process that left the tree keeps standard error open, so the
          # reader is waited for as long as an answer is, and no longer.
          @reader.join(@time_limit) unless @killed
          [status, @written]
        end

        # A helper's output closes before it has exited, so ending its tree
        # at once would give the status that ending it gives, not its own.
        private def fail_after_exit
          @wait.join(@stop_limit)
          fail!
        end

        private def fail!(what = nil)
          status, written = finish
          # A status on exit, or a signal on macOS and Linux.
          ending = [status.exitstatus && "status #{status.exitstatus}", status.termsig && "signal #{status.termsig}"].join
          what ||= "exited with #{ending} before it answered"
          text = written.strip
          raise Core::PluginError, "called helper #{@name}, which #{what}#{", and wrote:\n#{text}" unless text.empty?}"
        end
      end
    end
  end
end
