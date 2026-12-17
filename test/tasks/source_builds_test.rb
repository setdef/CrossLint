# frozen_string_literal: true

require "test_helper"
require "rubygems/package"
require_relative "../../tasks/source_builds"

# tasks/source_builds.rb in a folder of these tests' own, with precompiled
# gems it builds there, each containing the extensions of the ABIs it names.
class SourceBuildsTest < Minitest::Test
  LINUX = "ferro-kdl-0.6.0-x86_64-linux-gnu.gem"
  MAC = "ferro-kdl-0.6.0-arm64-darwin.gem"

  def setup
    @root = Dir.mktmpdir("source-builds")
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_locks_a_gem_as_its_source_gem_alone_when_its_precompiled_gem_lacks_the_abis_extension_and_says_so
    write("Gemfile.lock", lock)
    precompiled(LINUX, "4.0.0", "4.1.0+5")

    status, err = source_builds("4.1.0+8")

    assert_equal 0, status
    assert_equal lock.lines.grep_v(/ferro-kdl \(0\.6\.0-/).join, read("Gemfile.lock")
    assert_equal "tasks/source_builds.rb: #{LINUX} has no extension for Ruby 4.1.0+8, so the build compiles ferro-kdl's source gem\n", err
  end

  def test_keeps_the_line_endings_of_a_lock_checked_out_with_crlf
    write("Gemfile.lock", lock.gsub("\n", "\r\n"))
    precompiled(LINUX, "4.0.0", "4.1.0+5")

    status, = source_builds("4.1.0+8")

    assert_equal [0, lock.lines.grep_v(/ferro-kdl \(0\.6\.0-/).join.gsub("\n", "\r\n")], [status, read("Gemfile.lock")]
  end

  def test_leaves_the_lock_as_it_is_when_the_precompiled_gem_contains_the_abis_extension
    write("Gemfile.lock", lock)
    precompiled(LINUX, "4.0.0", "4.1.0+8")

    status, err = source_builds("4.1.0+8")

    assert_equal [0, "", lock], [status, err, read("Gemfile.lock")]
  end

  def test_judges_the_precompiled_gem_bundler_installs_on_this_platform
    write("Gemfile.lock", lock)
    precompiled(MAC, "4.1.0+5")

    status, = source_builds("4.1.0+8", platform: Gem::Platform.new("arm64-darwin-25"))

    assert_equal 0, status
    refute_match(/ferro-kdl \(0\.6\.0-/, read("Gemfile.lock"))
  end

  def test_leaves_the_lock_as_it_is_where_bundler_installs_the_source_gem_already
    write("Gemfile.lock", lock)

    status, err = source_builds("4.1.0+8", platform: Gem::Platform.new("aarch64-linux"))

    assert_equal [0, "", lock], [status, err, read("Gemfile.lock")]
  end

  def test_refuses_when_the_lock_has_no_source_gem_to_compile_and_writes_nothing
    without_source = lock.lines.reject { |line| line.match?(/ferro-kdl \(0\.6\.0\)/) || line.include?("rb_sys (~>") }.join
    write("Gemfile.lock", without_source)
    precompiled(LINUX, "4.1.0+5")

    status, err = source_builds("4.1.0+8")

    assert_equal [1, without_source], [status, read("Gemfile.lock")]
    assert_equal "tasks/source_builds.rb: #{LINUX} has no extension for Ruby 4.1.0+8, and Gemfile.lock lacks a source gem of " \
      "ferro-kdl 0.6.0 to compile; run bundle lock --add-platform ruby\n", err
  end

  def test_refuses_when_vendor_cache_lacks_the_precompiled_gem
    write("Gemfile.lock", lock)

    status, err = source_builds("4.1.0+8")

    assert_equal [1, lock], [status, read("Gemfile.lock")]
    assert_equal "tasks/source_builds.rb: #{File.join(@root, 'vendor/cache', LINUX)} is missing; run tasks/release_gems.rb first\n", err
  end

  private def source_builds(abi, platform: Gem::Platform.new("x86_64-linux"))
    err = StringIO.new
    status = SourceBuilds.new(root: @root, abi:, platform:, err:).call
    [status, err.string]
  end

  # A lock with ferro-kdl's source gem and its precompiled gems for Linux
  # and macOS, as Gemfile.lock locks them, with a gem on either side.
  private def lock
    <<~LOCK
      GEM
        remote: https://rubygems.org/
        specs:
          erubi (1.13.1)
          ferro-kdl (0.6.0)
            rb_sys (~> 0.9.129)
          ferro-kdl (0.6.0-arm64-darwin)
          ferro-kdl (0.6.0-x86_64-linux-gnu)
          ffi (1.17.4)

      PLATFORMS
        arm64-darwin
        ruby
        x86_64-linux

      CHECKSUMS
        erubi (1.13.1) sha256=#{'1' * 64}
        ferro-kdl (0.6.0) sha256=#{'2' * 64}
        ferro-kdl (0.6.0-arm64-darwin) sha256=#{'3' * 64}
        ferro-kdl (0.6.0-x86_64-linux-gnu) sha256=#{'4' * 64}
        ffi (1.17.4) sha256=#{'5' * 64}

      BUNDLED WITH
        4.1.0
    LOCK
  end

  # A precompiled gem in vendor/cache that contains an extension for each ABI.
  private def precompiled(file, *abis)
    path = File.join(@root, "vendor/cache", file)
    FileUtils.mkdir_p(File.dirname(path))
    spec = Gem::Specification.new("ferro-kdl", "0.6.0") { |one| one.platform = file[/0\.6\.0-(.+)\.gem\z/, 1] }
    files = StringIO.new
    Gem::Package::TarWriter.new(files) do |tar|
      abis.each { |abi| tar.add_file("lib/ferro/kdl/#{abi}/ferro_kdl.so", 0o755) { |so| so.write("so") } }
    end
    File.open(path, "wb") do |io|
      Gem::Package::TarWriter.new(io) do |gem|
        gem.add_file("metadata.gz", 0o644) { |metadata| metadata.write(Zlib.gzip(spec.to_yaml)) }
        gem.add_file("data.tar.gz", 0o644) { |data| data.write(Zlib.gzip(files.string)) }
      end
    end
  end

  private def write(name, text)
    path = File.join(@root, name)
    FileUtils.mkdir_p(File.dirname(path))
    File.binwrite(path, text)
  end

  private def read(name) = File.binread(File.join(@root, name))
end
