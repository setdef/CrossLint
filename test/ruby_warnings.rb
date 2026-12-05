# frozen_string_literal: true

require "rbconfig"

# Catches each warning Ruby gives about a file of this project, so that a
# run of the tests ends with a failure that names every one. Ruby warns of
# a file as it loads or runs (a redefined method, an unused variable), and
# a warning never fails a run by itself. A warning about a gem or about
# Ruby's own files isn't the project's to fix, so it is left alone.
#
# `RubyWarnings.install` hooks Warning.warn, the one place every Ruby
# warning passes, load-time ones included. Each test task loads
# test/catch_ruby_warnings.rb before any other file, so that the hook is
# there when the files of the project load.
class RubyWarnings
  # The folders of the project, under its root, whose files' warnings count.
  FOLDERS = %w[lib exe tasks test plugins].freeze

  # Ruby starts a warning about a file with its path and line.
  LOCATION = /\A(?<path>.+?):(?<line>\d+): warning: /

  WINDOWS = RbConfig::CONFIG.fetch("host_os").match?(/mswin|mingw/)

  # Passes each warning to the catch that is installed, then on to Ruby,
  # which prints it as it always did.
  module Hook
    def warn(message, **)
      RubyWarnings.installed&.record(message)
      super
    end
  end

  class << self
    # The catch that watches Warning, or nil before `install`.
    attr_reader :installed

    # Starts watching every warning for the files under `root`, and, as the
    # process ends, prints them all and makes the process fail. Installing
    # again replaces the catch.
    def install(root:, out: $stderr)
      Warning.singleton_class.prepend(Hook) unless Warning.singleton_class.include?(Hook)
      @installed = new(root:)
      at_exit { @installed.finish(out:) }
      @installed
    end
  end

  # The warnings about the project's files, each as Ruby worded it.
  attr_reader :caught

  # Watches the files under `root`, whose paths in a warning may be
  # relative to the folder the process started in.
  def initialize(root:, start: Dir.pwd)
    @roots = [File.expand_path(root), File.realpath(root)].uniq
    @start = start
    @caught = []
    @lock = Mutex.new
  end

  # Keeps `message` when it is a warning about a file of the project.
  def record(message)
    path = message[LOCATION, :path]
    @lock.synchronize { @caught << message.chomp } if path && project?(path)
  end

  # Prints each warning caught, and the file and line it is about, then
  # ends the process with a failure. Does nothing when none was caught.
  def finish(out: $stderr)
    return if @caught.empty?

    times = (@caught.size == 1) ? "time" : "times"
    out.puts "Ruby warned #{@caught.size} #{times} about the project's files (#{FOLDERS.join(', ')}). Fix the cause of each:"
    @caught.each { |message| out.puts "  #{message}" }
    exit 1
  end

  # Ruby gives a file's real path when it loads one, and a folder reached
  # through a link has two paths, so both the path as written and its real
  # path are measured against both paths of the root.
  private def project?(path)
    full = File.expand_path(path, @start)
    names = [full, (File.realpath(full) if File.exist?(full))].compact.map { |name| fold(name) }
    folders = @roots.product(FOLDERS).map { |root, folder| fold(File.join(root, folder, "/")) }
    names.product(folders).any? { |name, folder| name.start_with?(folder) }
  end

  private def fold(path) = WINDOWS ? path.downcase : path
end
