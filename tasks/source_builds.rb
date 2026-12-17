# frozen_string_literal: true

# Locks a gem that tasks/release_gems.rb fetches from its GitHub release
# as its source gem alone when its precompiled gem for this platform has
# no extension for the Ruby ABI of Fledge's runtime, so that Fledge
# compiles the gem with the runtime's Ruby, and the app's Bundler sets up
# the gem Fledge compiled.
#
# A Ferro precompiled gem contains an extension for each Ruby ABI it was
# built for, such as lib/ferro/kdl/4.1.0+5/, and its
# required_ruby_version admits every prerelease of Ruby 4.1.0, whichever
# ABI that prerelease has. Fledge takes a gem's source build only when
# the precompiled build's required_ruby_version excludes the runtime's
# Ruby, so on a runtime of another ABI it would take the precompiled gem,
# and the app would stop when it required the gem, with "incompatible ABI
# version of binary".
#
#   ruby tasks/source_builds.rb ABI
#
# ABI is RbConfig::CONFIG["ruby_version"] of the runtime's Ruby, such as
# 4.1.0+8. The script reads each precompiled gem from vendor/cache, where
# tasks/release_gems.rb put it, and rewrites Gemfile.lock without the
# precompiled gems of each gem that needs its source build. rake build runs
# it before Fledge builds, and puts Gemfile.lock back afterwards.

require "rubygems/package"
require_relative "release_gems"

class SourceBuilds
  # `platform` is the one Bundler installs for, as in ReleaseGems.
  def initialize(root:, abi:, platform: Gem::Platform.local, err: $stderr)
    @root = root
    @abi = abi
    @platform = platform
    @err = err
  end

  # Rewrites Gemfile.lock for each gem whose precompiled gem lacks the
  # extension, in the line endings it has (a checkout on Windows gives it
  # CRLF), and gives the exit status for the script.
  def call
    lock = File.binread(path)
    ending = lock.include?("\r\n") ? "\r\n" : "\n"
    text = lock.gsub("\r\n", "\n")
    rewritten = lacking.reduce(text) { |locked, one| source_only(locked, one) }
    File.binwrite(path, rewritten.gsub("\n", ending)) unless rewritten == text
    0
  rescue ReleaseGems::Failed => failed
    @err.puts "tasks/source_builds.rb: #{failed.message}"
    1
  end

  private def path = File.join(@root, "Gemfile.lock")

  # The precompiled gems Bundler would install here that have no
  # extension for the ABI.
  private def lacking
    ReleaseGems.new(root: @root, platform: @platform).chosen.reject { |one| one.platform == Gem::Platform::RUBY || extension?(one) }
  end

  private def extension?(one)
    file = File.join(@root, ReleaseGems::CACHE, one.file)
    raise ReleaseGems::Failed, "#{file} is missing; run tasks/release_gems.rb first" unless File.file?(file)

    Gem::Package.new(file).contents.any? { |entry| entry.split("/").include?(@abi) }
  end

  # The lock without the gem's precompiled gems, in its specs and its
  # CHECKSUMS, which leaves its source gem.
  private def source_only(text, one)
    version = one.release[/\A[^-]+/]
    gem = "#{Regexp.escape(one.name)} \\(#{Regexp.escape(version)}"
    unless text.match?(/^    #{gem}\)$/)
      raise ReleaseGems::Failed, "#{one.file} has no extension for Ruby #{@abi}, and Gemfile.lock lacks a source gem of " \
        "#{one.name} #{version} to compile; run bundle lock --add-platform ruby"
    end

    @err.puts "tasks/source_builds.rb: #{one.file} has no extension for Ruby #{@abi}, so the build compiles #{one.name}'s source gem"
    text.gsub(/^    #{gem}-[^)]+\)\n(?: {6}.*\n)*/, "").gsub(/^  #{gem}-[^)]+\)(?: sha256=\h+)?\n/, "")
  end
end

exit SourceBuilds.new(root: File.expand_path("..", __dir__), abi: ARGV.fetch(0) { abort "usage: ruby tasks/source_builds.rb ABI" }).call if $PROGRAM_NAME == __FILE__
