# frozen_string_literal: true

require "rbconfig"
require "tmpdir"

# Runs the steps of rake check, each a command in a process of its own, in
# lanes that run at the same time; a lane runs its steps one after
# another. Each step's output, standard error joined to standard output,
# goes to a file of its own, and is printed whole, in the order the lanes
# list the steps, once that step and every step listed before it have
# ended, so that the output of steps that run at once never interleaves.
# Every step runs, whichever fails.
class Gate
  # A step that has ended: its name, whether it passed, how many seconds
  # it took, and what it printed.
  Ended = Data.define(:step, :passed, :seconds, :output)

  # How long, in seconds, the steps an interruption stops have to end
  # before they are killed.
  GRACE = 10

  # On Windows, Ctrl-C reaches every process of the console, and a Ctrl-C
  # that Ruby sends ends every Ruby there, so a step that is still running
  # is killed. Elsewhere each step leads a process group of its own, which
  # gets the SIGINT that Ctrl-C would send, the processes the step started
  # included.
  WINDOWS = RbConfig::CONFIG.fetch("host_os").match?(/mswin|mingw/)
  GROUP = WINDOWS ? {} : { pgroup: true }

  # `lanes` lists the names of each lane's steps; `command` gives the
  # command that runs a step, by its name; `env` gives, by name, what to set
  # in a step's environment.
  def initialize(lanes, command:, env: {}, out: $stdout)
    @lanes = lanes
    @steps = lanes.flatten
    @command = command
    @env = env
    @out = out
    @running = {}
    @lock = Mutex.new
    @stopped = false
  end

  # Runs every lane at once, prints each step's output as it goes, and
  # gives the names of the steps that failed. When interrupted, as by
  # Ctrl-C, it starts no more steps, stops the ones still running, and
  # raises again.
  def call
    Dir.mktmpdir("crosslint-gate") do |folder|
      ended = @steps.to_h { |step| [step, Thread::Queue.new] }
      lanes = @lanes.map { |steps| Thread.new { steps.each { |step| ended.fetch(step).push(run(step, folder) || break) } } }
      begin
        @steps.filter_map { |step| report(ended.fetch(step).pop) }
      ensure
        stop
        lanes.each(&:join)
      end
    end
  end

  private def run(step, folder)
    log = File.join(folder, "#{@steps.index(step)}.log")
    started = now
    pid = @lock.synchronize do
      return if @stopped

      @running[step] = Process.spawn(@env.fetch(step, {}), *@command.call(step), in: File::NULL, out: [log, "w"], err: %i[child out], **GROUP)
    end
    _, status = Process.wait2(pid)
    @lock.synchronize { @running.delete(step) }
    Ended.new(step:, passed: status.success?, seconds: now - started, output: File.binread(log))
  rescue SystemCallError => error
    Ended.new(step:, passed: false, seconds: now - started, output: "#{error.message}\n")
  end

  private def report(ended)
    verdict = ended.passed ? "passed" : "failed"
    @out.puts "rake check: #{ended.step} #{verdict} in #{format('%.1f', ended.seconds)} s"
    @out.write(ended.output)
    @out.puts unless ended.output.empty? || ended.output.end_with?("\n")
    @out.puts "rake check: #{ended.step} failed, above" unless ended.passed
    @out.flush
    ended.step unless ended.passed
  end

  # Starts no more steps, sends each running step SIGINT, and kills the
  # ones still running GRACE seconds later.
  private def stop
    running = @lock.synchronize do
      @stopped = true
      @running.values
    end
    return if running.empty?

    running.each { |pid| signal(WINDOWS ? :KILL : :INT, pid) }
    deadline = now + GRACE
    sleep 0.01 until @lock.synchronize { @running.empty? } || now > deadline
    @lock.synchronize { @running.values }.each { |pid| signal(:KILL, pid) }
  end

  private def signal(name, pid)
    Process.kill(name, WINDOWS ? pid : -pid)
  rescue SystemCallError
    nil
  end

  private def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
end
