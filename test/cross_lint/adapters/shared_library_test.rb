# frozen_string_literal: true

require "test_helper"

# C functions through fiddle, on each system: kernel32.dll on Windows, as
# JobObject calls it, and the C library on macOS and Linux, which the
# program has loaded.
class SharedLibraryTest < Minitest::Test
  cover "CrossLint::Adapters::SharedLibrary*"

  SharedLibrary = CrossLint::Adapters::SharedLibrary

  # The library and how it reports a failed call; a function that gives
  # the process's own pid; one that gives the length of a string, which it
  # takes as a pointer; and one that fails, with what it returns and the
  # error it reports, for a bad handle or file descriptor.
  LIBRARY, ERROR, PID, LENGTH, FAILING, FAILED, BAD = {
    true => ["kernel32", :win32_last_error, "GetCurrentProcessId", "lstrlenA", ["CloseHandle", %i[pointer], nil], 0, 6],
    false => [nil, :last_error, "getpid", "strlen", ["close", %i[int], -1], -1, Errno::EBADF::Errno],
  }.fetch(CrossLint::Adapters::ProcessHelpers::WINDOWS)

  def test_calls_a_function_of_the_library
    library = SharedLibrary.new(LIBRARY, ERROR)

    assert_equal Process.pid, library.call(PID, [], :int)
    assert_equal 5, library.call(LENGTH, %i[pointer], :int, "fives")
  end

  def test_reads_the_error_of_a_call_that_failed
    library = SharedLibrary.new(LIBRARY, ERROR)
    name, arguments, value = FAILING

    assert_equal [FAILED, BAD], [library.call(name, arguments, :int, value), library.last_error]
  end
end
