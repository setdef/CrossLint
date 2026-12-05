# frozen_string_literal: true

# Runs Steep's check, with the command it is given as arguments, and exits
# with 1 when Steep logs an error, though it reports no type error
# (rake steep).
#
# Steep logs a problem inside its own checking, such as a type relation
# it could not decide, as a line that starts with a time and ERROR, and
# goes on to report "No type error detected" and exit with 0.

require "open3"

module SteepCheck
  # A line of Steep's log at the level ERROR or above, which Steep prints
  # in the middle of a line of progress dots.
  LOGGED = /\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d{3}: (?:ERROR|FATAL): \[Steep .*/

  extend self

  def logged(output) = output.scan(LOGGED)
end

if $PROGRAM_NAME == __FILE__
  $stdout.sync = true
  output = +""
  status = Open3.popen2e(*ARGV) do |input, combined, waiter|
    input.close
    combined.each_char do |char|
      output << char
      print char
    end
    waiter.value
  end
  logged = SteepCheck.logged(output)
  warn "rake steep: Steep logged #{logged.size} #{(logged.size == 1) ? 'error' : 'errors'}, shown above" unless logged.empty?
  exit((status.success? && logged.empty?) ? 0 : 1)
end
