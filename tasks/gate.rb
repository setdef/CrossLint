# frozen_string_literal: true

require "tmpdir"
require_relative "../lib/cross_lint/adapters/process_helpers"

# Runs the steps of rake check, each a command in a process tree of its
# own, in lanes that run at the same time; a lane runs its steps one after
# another. Each step's output, standard error joined to standard output,
# goes to a file of its own, and is printed whole, in the order the lanes
# list the steps, once that step and every step listed before it have
# ended, so that the output of steps that run at once never interleaves.
# Every step runs, whichever fails. A step runs in the kind of process tree
# CrossLint runs a plugin's helper in, so that the gate ends a step with
# everything it started, as CrossLint ends a helper, on every system.
class Gate
  # The gate is CrossLint's own tool, so it reaches past the privacy of the
  # classes that run a plugin's helper, which const_get ignores.
  Adapters = CrossLint.const_get(:Adapters)
  PluginError = CrossLint.const_get(:Core)::PluginError
  private_constant :Adapters, :PluginError

  # A step that has ended: its name, whether it passed, how many seconds
  # it took, and what it printed.
  Ended = Data.define(:step, :passed, :seconds, :output)

  # `lanes` lists the names of each lane's steps, and `except` the names of
  # those to leave out of their lanes; `command` gives the
  # command that runs a step, by its name; `env` gives, by name, what to set
  # in a step's environment; `tree` starts each step and holds what it
  # starts, as CrossLint's process trees do.
  def initialize(lanes, command:, env: {}, out: $stdout, tree: Adapters::ProcessHelpers::TREE, except: [])
    @lanes = lanes.map { |steps| steps - except }
    @steps = @lanes.flatten
    @command = command
    @env = env
    @out = out
    @tree_class = tree
    @running = {}
    @lock = Mutex.new
    @stopped = false
  end

  # Runs every lane at once, prints each step's output as it goes, and
  # gives the names of the steps that failed. When interrupted, as by
  # Ctrl-C, it starts no more steps, ends the ones still running with
  # everything they started, and raises again.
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

  # Once the step has exited, its tree is ended too, which ends whatever
  # the step left running. A step its tree can't hold has been ended by
  # the tree, since the gate couldn't end what it starts.
  private def run(step, folder)
    log = File.join(folder, "#{@steps.index(step)}.log")
    started = now
    wait = @lock.synchronize do
      return if @stopped

      Process.detach(@tree_class.spawn(@command.call(step), @env.fetch(step, {}), log)).tap { |waiter| @running[step] = @tree_class.hold(waiter) }
    end
    status = wait.value
    @lock.synchronize { @running.delete(step) }&.kill
    Ended.new(step:, passed: status.success?, seconds: now - started, output: File.binread(log))
  rescue SystemCallError => error
    Ended.new(step:, passed: false, seconds: now - started, output: "#{error.message}\n")
  rescue PluginError => error
    Ended.new(step:, passed: false, seconds: now - started, output: "the step #{error.message}, so rake check ended it\n")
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

  # Starts no more steps, and ends each running step's tree at once, as
  # CrossLint ends its helpers' trees on a signal.
  private def stop
    @lock.synchronize do
      @stopped = true
      @running.each_value(&:kill)
      @running.clear
    end
  end

  private def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
end
