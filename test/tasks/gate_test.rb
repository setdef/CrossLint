# frozen_string_literal: true

require "test_helper"
require "rbconfig"
require "timeout"
require_relative "../../tasks/gate"

# tasks/gate.rb, with steps that are short Ruby scripts.
class GateTest < Minitest::Test
  TREE = CrossLint.const_get(:Adapters)::ProcessHelpers::TREE
  PluginError = CrossLint.const_get(:Core)::PluginError

  # The longest a test waits for an event, in seconds. A test that waits
  # for one fails when it hasn't come by then, and nothing else decides how
  # long a test takes.
  EVENT_LIMIT = 30

  def setup
    @folder = Dir.mktmpdir("crosslint-gate-test")
    @out = StringIO.new
  end

  def teardown
    FileUtils.rm_rf(@folder)
  end

  def test_prints_each_step_whole_in_the_order_the_lanes_list_them
    marker = File.join(@folder, "fast-ended")
    scripts = {
      "slow" => "require 'timeout'; Timeout.timeout(#{EVENT_LIMIT}) { sleep 0.01 until File.exist?(#{marker.inspect}) }; puts 'slow one'; $stdout.flush; warn 'slow two'",
      "fast" => "puts 'fast'; File.write(#{marker.inspect}, '')",
    }

    failed = gate([["slow"], ["fast"]], scripts).call

    assert_empty failed
    assert_match(/\Arake check: slow passed in \d+\.\d s\nslow one\nslow two\nrake check: fast passed in \d+\.\d s\nfast\n\z/, @out.string)
  end

  def test_runs_every_step_and_gives_the_ones_that_failed
    scripts = { "lint" => "puts 'bad style'; exit 3", "after" => "puts 'ran'", "tests" => "warn 'a test failed'; exit 1" }

    failed = gate([%w[lint after], ["tests"]], scripts).call

    assert_equal %w[lint tests], failed
    assert_match(/^rake check: lint failed in \d+\.\d s\nbad style\nrake check: lint failed, above\n/, @out.string)
    assert_includes @out.string, "ran\n"
    assert_match(/^rake check: tests failed in \d+\.\d s\na test failed\nrake check: tests failed, above\n\z/, @out.string)
  end

  def test_leaves_out_the_steps_it_is_told_to_and_runs_the_rest_of_their_lanes
    scripts = { "lint" => "puts 'linted'", "site" => "puts 'built'", "tests" => "puts 'tested'" }

    failed = gate([%w[lint site], ["tests"]], scripts, except: ["site"]).call

    assert_empty failed
    assert_match(/\Arake check: lint passed in \d+\.\d s\nlinted\nrake check: tests passed in \d+\.\d s\ntested\n\z/, @out.string)
  end

  def test_runs_a_lane_s_steps_one_after_another_each_with_its_environment
    log = File.join(@folder, "log")
    script = "File.write(#{log.inspect}, ENV.fetch('STEP_SAYS', 'nothing') + \"\\n\", mode: 'a')"

    Gate.new([%w[first second]], command: -> (_) { [RbConfig.ruby, "-e", script] }, env: { "second" => { "STEP_SAYS" => "second" } }, out: @out).call

    assert_equal "nothing\nsecond\n", File.read(log)
  end

  def test_says_a_step_whose_program_is_missing_failed
    failed = Gate.new([["gone"]], command: -> (_) { [File.join(@folder, "no-such-program")] }, out: @out).call

    assert_equal ["gone"], failed
    assert_match(/^rake check: gone failed in \d+\.\d s\n.*no-such-program/, @out.string)
  end

  def test_ends_and_fails_a_step_that_cant_be_put_in_a_tree
    pid_file = File.join(@folder, "pid")
    unholding = Class.new(TREE) do
      define_method(:initialize) do |_pid|
        Timeout.timeout(EVENT_LIMIT) { sleep 0.01 until File.size?(pid_file) }
        raise PluginError, "couldn't be put in a tree"
      end
    end

    failed = gate([["held"]], { "held" => "File.write(#{pid_file.inspect}, Process.pid.to_s); sleep 60" }, tree: unholding).call

    assert_equal ["held"], failed
    assert_match(/\Arake check: held failed in \d+\.\d s\nthe step couldn't be put in a tree, so rake check ended it\nrake check: held failed, above\n\z/, @out.string)
    assert_raises(Errno::ESRCH) { Process.kill(0, File.read(pid_file).to_i) }
  end

  def test_ends_a_process_a_step_left_running_when_the_step_exits
    pid_file = File.join(@folder, "child.pid")
    child = "File.write(#{pid_file.inspect}, Process.pid.to_s); sleep 60"
    step = "spawn(#{RbConfig.ruby.inspect}, '-e', #{child.inspect}); require 'timeout'; Timeout.timeout(#{EVENT_LIMIT}) { sleep 0.01 until File.size?(#{pid_file.inspect}) }"

    failed = gate([["leaves"]], { "leaves" => step }).call

    assert_empty failed
    assert_ended File.read(pid_file).to_i
  end

  # The step starts a process that ignores Ctrl-C only once the step's
  # tree holds the step, as a step that starts one after Ruby has loaded
  # always does, and the gate is interrupted once that process ignores it.
  def test_ends_every_running_step_and_every_process_it_started_when_interrupted_and_starts_no_more
    held = File.join(@folder, "held")
    pids = %w[step child].map { |process| File.join(@folder, "#{process}.pid") }
    started = File.join(@folder, "started")
    child = "trap(:INT, :IGNORE); File.write(#{pids.last.inspect}, Process.pid.to_s); sleep 60"
    long = "require 'timeout'; Timeout.timeout(#{EVENT_LIMIT}) { sleep 0.01 until File.exist?(#{held.inspect}) }; " \
      "spawn(#{RbConfig.ruby.inspect}, '-e', #{child.inspect}); File.write(#{pids.first.inspect}, Process.pid.to_s); sleep 60"
    scripts = { "long" => long, "next" => "File.write(#{started.inspect}, '')" }
    running = Thread.new { gate([%w[long next]], scripts, tree: telling(held)).call }
    running.report_on_exception = false
    Timeout.timeout(EVENT_LIMIT) { sleep 0.01 until pids.all? { |pid| File.size?(pid) } }

    running.raise(Interrupt)

    assert_raises(Interrupt) { running.join }
    pids.each { |pid| assert_ended File.read(pid).to_i }
    refute_path_exists started
  end

  # Each step writes LF, as on every system: Ruby on Windows writes CRLF
  # to a file in text mode, and the gate prints what a step wrote as it is.
  private def gate(lanes, scripts, **)
    Gate.new(lanes, command: -> (step) { [RbConfig.ruby, "-e", "$stdout.binmode; $stderr.binmode; #{scripts.fetch(step)}"] }, out: @out, **)
  end

  # This system's tree, which writes the file `held` once it holds a step.
  private def telling(held)
    Class.new(TREE) do
      define_method(:initialize) do |pid|
        super(pid)
        File.write(held, "")
      end
    end
  end

  # Fails unless the process `pid` ends within EVENT_LIMIT seconds. A
  # process that has been ended can still be signaled until it is reaped,
  # by its parent or, once the parent has ended, by the system.
  private def assert_ended(pid)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + EVENT_LIMIT
    sleep 0.01 while (alive = running?(pid)) && Process.clock_gettime(Process::CLOCK_MONOTONIC) < deadline

    refute alive, "process #{pid} is still running"
  end

  private def running?(pid)
    Process.kill(0, pid)
    true
  rescue Errno::ESRCH
    false
  end
end
