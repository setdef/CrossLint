# frozen_string_literal: true

require "fileutils"
require "rbconfig"
require "tmpdir"

# Each signal this system can send crosslint, sent while crosslint waits
# on a plugin's helper that has started a process of its own: what
# crosslint said on standard error, the number of the signal that the way
# it ended gives, and the processes it left running. ExeTest runs it on
# exe/crosslint, and rake build:check on the built app, so a clone and the
# app are held to the same account of an interruption.
class Interruption
  # A project whose plugin's helper, once it has a request, starts a
  # process that outlives it, writes the process IDs of both, and never
  # answers.
  PROJECT = {
    ".config/crosslint/config.kdl" => %(plugin ".config/crosslint/slow"\n),
    ".config/crosslint/slow/plugin.kdl" => <<~KDL,
      artifact "item" {
        primary "src/{path}.txt"
      }
      helper "hangs" command="sh" file="hangs.sh"
      rule "hangs" helper="hangs"
      policy "slow" {
        applies-to "item"
        rule "hangs"
      }
    KDL
    ".config/crosslint/slow/hangs.sh" => "read -r line\nsleep 60 &\necho $! > child.pid\necho $$ > helper.pid\nwait\n",
    "src/a.txt" => "",
  }.freeze

  # Turns Ctrl-C handling back on, which a new process group on Windows
  # starts without, so that the program it then starts, which inherits
  # it, handles Ctrl-C; ignores Ctrl-C itself; and exits with the
  # program's status.
  CTRL_C_ON = 'require "cross_lint/adapters/shared_library"; ' \
    'CrossLint.const_get(:Adapters)::SharedLibrary.new("kernel32", :win32_last_error).call("SetConsoleCtrlHandler", %i[pointer int], :int, nil, 0); ' \
    'trap("INT", "IGNORE"); Process.wait(spawn(*ARGV)); exit $?.exitstatus'

  # How to start a program so that it can be signaled, each signal this
  # system can send it, by name, with how to send it, and the number of
  # the signal that the way the program ended gives. Ruby on Windows sends
  # no SIGTERM (Process.kill raises EINVAL), and Ctrl-C reaches only the
  # process group it is sent to there once the group handles Ctrl-C
  # again; Process.kill(:INT) sends Ctrl-Break, which Windows ends a
  # process on outright. On Windows, crosslint exits with 128 and the
  # signal's number; elsewhere, the signal ends it.
  SYSTEMS = {
    true => {
      command: [RbConfig.ruby, "-I", File.expand_path("../lib", __dir__), "-e", CTRL_C_ON],
      spawn: { new_pgroup: true },
      signals: { "INT" => -> (pid) { CrossLint.const_get(:Adapters)::SharedLibrary.new("kernel32", :win32_last_error).call("GenerateConsoleCtrlEvent", %i[int int], :int, 0, pid) } },
      ended_on: -> (status) { status.exitstatus - 128 },
    },
    false => {
      command: [],
      spawn: {},
      signals: { "INT" => -> (pid) { Process.kill(:INT, pid) }, "TERM" => -> (pid) { Process.kill(:TERM, pid) } },
      ended_on: lambda(&:termsig),
    },
  }.fetch(RbConfig::CONFIG.fetch("host_os").match?(/mswin|mingw/))

  # The longest it waits for an event, in seconds.
  EVENT_LIMIT = 30

  # What one signal did: `said`, what crosslint wrote to standard error;
  # `ended_on`, the number of the signal its way of ending gives; and
  # `left`, the IDs of the helper's processes still running.
  Result = Data.define(:said, :ended_on, :left)

  # Raised when an event doesn't come within EVENT_LIMIT seconds.
  class Timeout < StandardError; end

  def self.signals = SYSTEMS.fetch(:signals).keys

  # `program` is the command that runs crosslint, and `env` what to set
  # in its environment.
  def initialize(program, env: {})
    @program = program
    @env = env
  end

  # Runs crosslint check on PROJECT, in a folder of its own, sends it the
  # signal `name` once the helper has started its process, and says what
  # the signal did.
  def call(name)
    Dir.mktmpdir("crosslint") do |project|
      PROJECT.each do |path, text|
        FileUtils.mkdir_p(File.dirname(File.join(project, path)))
        File.binwrite(File.join(project, path), text)
      end
      system("git", "init", "-q", chdir: project, out: File::NULL) || raise("git init failed in #{project}")
      signaled(project, name)
    end
  end

  private def signaled(project, name)
    reader, writer = IO.pipe
    pid = Process.spawn(@env, *SYSTEMS.fetch(:command), *@program, "check", "-C", project, in: File::NULL, out: File::NULL, err: writer, **SYSTEMS.fetch(:spawn))
    writer.close
    files = %w[helper child].map { |file| File.join(project, "#{file}.pid") }
    waited_for("the helper to start a process") { files.all? { |file| File.size?(file) } }
    SYSTEMS.fetch(:signals).fetch(name).call(pid)
    status = waited_for("crosslint to exit") { Process.wait2(pid, Process::WNOHANG)&.last }
    pids = files.map { |file| File.read(file).strip }
    Result.new(said: reader.read, ended_on: SYSTEMS.fetch(:ended_on).call(status), left: pids.reject { ended?(it) })
  ensure
    Process.kill(:KILL, pid) if pid && !status
    reader&.close
  end

  # Whether the process `pid` has ended, asked until EVENT_LIMIT seconds
  # have passed, when it answers false. The helper's sh writes IDs that
  # only the sh of the same system knows, MSYS2's on Windows.
  private def ended?(pid)
    waited_for("process #{pid} to end") { !system("sh", "-c", "kill -0 #{pid} 2>/dev/null") }
  rescue Timeout
    false
  end

  # What the block returns once it is truthy, asked until EVENT_LIMIT
  # seconds have passed, when it raises Timeout.
  private def waited_for(what)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + EVENT_LIMIT
    sleep 0.01 until (done = yield) || Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
    done || raise(Timeout, "gave up waiting #{EVENT_LIMIT} seconds for #{what}")
  end
end
