# frozen_string_literal: true

require "test_helper"

# The process-group calls of macOS and Linux, run on every system against
# Ruby's Process and Open3 as they are kept in memory. ProcessTreeTest
# makes them through Ruby's own, on macOS and Linux.
class PosixTest < Minitest::Test
  cover "CrossLint::Adapters::Posix*"

  Posix = CrossLint::Adapters::Posix

  # The methods of Ruby's Process that the calls use, as macOS and Linux
  # answer them: the group of each process, by pid, and each signal sent
  # with the pid it was sent to.
  class MemoryProcess
    attr_reader :signals

    # `groups` has the group of each process, by pid.
    def initialize(groups = {})
      @groups = groups
      @signals = []
    end

    def getpgid(pid) = @groups.fetch(pid) { raise Errno::ESRCH }

    def kill(signal, pid)
      @signals << [signal, pid]
      1
    end
  end

  # Ruby's Open3, which says what it was asked for, and starts the process
  # in the group of the caller, since Windows has no other.
  class MemoryOpen3
    attr_reader :started

    def initialize
      @started = []
    end

    # The environment comes first in `command`, as Ruby's Open3 takes it.
    def popen3(*command, chdir:, pgroup:)
      @started << [command, { chdir:, pgroup: }]
      Open3.popen3(*command, chdir:)
    end
  end

  PID = 4242

  def test_starts_a_process_in_a_group_of_its_own_with_the_changes_to_its_environment
    starter = MemoryOpen3.new
    environment = { "KEPT" => "yes" }
    command = [RbConfig.ruby, "--disable=rubyopt", "-e", "exit ENV.fetch('KEPT') == 'yes'"]
    input, output, error, wait = Posix.new(starter:).popen3(command, Dir.pwd, environment)

    assert_equal [[[environment, *command], { chdir: Dir.pwd, pgroup: true }]], starter.started
    assert_equal 0, wait.value.exitstatus
  ensure
    [input, output, error].each { |pipe| pipe&.close }
  end

  def test_asks_for_the_group_of_a_process
    assert_equal 7, Posix.new(process: MemoryProcess.new({ PID => 7 })).group_of(PID)
    assert_raises(Errno::ESRCH) { Posix.new(process: MemoryProcess.new).group_of(PID) }
  end

  # A negative pid names the group whose leader has that pid.
  def test_sends_kill_to_every_process_in_the_group
    process = MemoryProcess.new
    Posix.new(process:).kill_group(PID)

    assert_equal [["KILL", -PID]], process.signals
  end
end
