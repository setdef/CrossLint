# frozen_string_literal: true

require "test_helper"
require "rubygems/package"
require "zlib"

# .github/scripts/smoke-archive.sh, run on archives of these tests' own, so
# that it doesn't need a build or a container. The archive's crosslint is a
# shell script. Each of its compiled files is ELF's magic number and then what
# ldd is to print for it, which a fake ldd on the PATH prints, so that the
# check of a Linux archive runs on every system.
class SmokeArchiveTest < Minitest::Test
  SCRIPT = File.join(ROOT, ".github/scripts/smoke-archive.sh")
  VERSION = File.read(File.join(ROOT, "crosslint.usage.kdl"))[/^version "(.+)"$/, 1]
  ARCHIVE = "crosslint-#{VERSION}-linux-x86_64.tar.gz".freeze
  # Written once for the whole run, since macOS can take a quarter of a second
  # more to start a program the first time it runs the program's file.
  FAKE_BIN = File.join(SANDBOX, "smoke-archive-bin")
  FileUtils.mkdir_p(FAKE_BIN)
  File.binwrite(File.join(FAKE_BIN, "ldd"), %(#!/bin/sh\nsed 1d "$1"\n))
  File.chmod(0o755, File.join(FAKE_BIN, "ldd"))

  VIOLATION = "db/1.up.sql: no down file at db/1.down.sql (smoke/reversible)"
  REPORTS_THE_VIOLATION = "echo '#{VIOLATION}'; exit 1".freeze

  # The archive's own libruby.so is "not found" too, since ldd doesn't look
  # for it where the app keeps it.
  LOADS = <<~LDD
    \tlibruby.so.4.1 => not found
    \tlibc.so.6 => /lib/x86_64-linux-gnu/libc.so.6 (0x00007f0000000000)
  LDD
  NEEDS_NEWER_GLIBC = <<~LDD
    app/ext.so: /lib/x86_64-linux-gnu/libc.so.6: version `GLIBC_2.99' not found (required by app/ext.so)
    \tlibc.so.6 => /lib/x86_64-linux-gnu/libc.so.6 (0x00007f0000000000)
  LDD
  NEEDS_NEWER_LIBSTDCXX_AND_LACKS_A_LIBRARY = <<~LDD
    app/ext.so: /lib/x86_64-linux-gnu/libstdc++.so.6: version `GLIBCXX_3.4.99' not found (required by app/ext.so)
    \tlibabsent.so.1 => not found
  LDD
  NEEDS_NEWER_LIBGCC = <<~LDD
    app/ext.so: /lib/x86_64-linux-gnu/libgcc_s.so.1: version `GCC_99.0.0' not found (required by app/ext.so)
    \tlibgcc_s.so.1 => /lib/x86_64-linux-gnu/libgcc_s.so.1 (0x00007f0000000000)
  LDD

  def setup = @folder = Dir.mktmpdir("smoke-archive")

  def teardown = FileUtils.remove_entry(@folder)

  def test_passes_an_archive_whose_check_reports_the_violation_and_whose_compiled_files_load
    status, out, err = smoke

    assert_equal [0, ""], [status.exitstatus, err], out
    assert_includes out, "crosslint check: #{VIOLATION}\n"
    assert_includes out, "ldd: none of 2 compiled files needs a newer glibc or libstdc++\n"
  end

  def test_rejects_an_archive_with_a_library_that_needs_a_newer_glibc
    assert_rejects_compiled_file "lib/ruby/gems/parser/ext.so", NEEDS_NEWER_GLIBC
  end

  def test_rejects_an_archive_with_a_library_that_needs_a_newer_libstdcxx_and_lacks_a_dependency
    assert_rejects_compiled_file "lib/native extension.so", NEEDS_NEWER_LIBSTDCXX_AND_LACKS_A_LIBRARY
  end

  def test_rejects_an_archive_with_a_library_that_needs_a_newer_version_of_another_library
    assert_rejects_compiled_file "lib/native/ext.so", NEEDS_NEWER_LIBGCC
  end

  def test_rejects_an_archive_with_a_program_that_needs_a_newer_glibc
    assert_rejects_compiled_file "bin/helper", NEEDS_NEWER_GLIBC
  end

  def test_rejects_an_archive_whose_check_passes_the_project
    assert_rejects_check "exit 0", status: 0
  end

  def test_rejects_an_archive_whose_check_exits_with_1_and_reports_no_violation
    assert_rejects_check "echo 'crosslint: cannot read the configuration'; exit 1", status: 1
  end

  def test_rejects_an_archive_whose_check_reports_the_violation_and_exits_with_0
    assert_rejects_check "echo '#{VIOLATION}'; exit 0", status: 0
  end

  def test_rejects_an_archive_whose_check_reports_the_violation_and_then_fails
    assert_rejects_check "echo '#{VIOLATION}'; exit 2", status: 2
  end

  def test_rejects_an_archive_whose_check_works_only_with_a_ruby_outside_it
    assert_rejects_check "command -v ruby >/dev/null || { echo 'ruby: not found'; exit 127; }; #{REPORTS_THE_VIOLATION}", status: 127
  end

  private def assert_rejects_compiled_file(path, ldd)
    status, _, err = smoke(compiled: { path => ldd })

    assert_equal 1, status.exitstatus, err
    assert_includes err, "smoke-archive.sh: this system can't load crosslint/#{path}:\n"
    assert_includes err, "smoke-archive.sh: compiled files that need newer libraries than this system has: 1 of 3\n"
  end

  private def assert_rejects_check(check, status:)
    result, _, err = smoke(check:)

    assert_equal 1, result.exitstatus, err
    assert_includes err, "smoke-archive.sh: crosslint check exited with #{status}:\n"
  end

  # Runs the script on an archive whose `crosslint check` runs the shell code
  # `check`, and which holds the compiled files of `compiled`, a hash of paths
  # and what ldd prints for each, besides two that load.
  private def smoke(check: REPORTS_THE_VIOLATION, compiled: {})
    program = <<~SH
      #!/bin/sh
      case $1 in
        --version) printf '%s\\n' 'crosslint #{VERSION}+e83c516' 'built for linux-x86_64' 'ruby 4.1.0' ;;
        --help) echo 'CrossLint #{VERSION}' ;;
        check) #{check} ;;
      esac
    SH
    libraries = { "lib/a.so" => LOADS, "lib/z.so" => LOADS }.merge(compiled)
    pack("crosslint" => program, **libraries.transform_values { |ldd| "\x7FELF\n#{ldd}" })
    env = { "PATH" => [FAKE_BIN, ENV.fetch("PATH")].join(File::PATH_SEPARATOR) }
    out, err, status = Open3.capture3(env, "bash", SCRIPT, ARCHIVE, chdir: @folder)
    [status, out, err]
  end

  private def pack(files)
    Zlib::GzipWriter.open(File.join(@folder, ARCHIVE)) do |gzip|
      Gem::Package::TarWriter.new(gzip) do |tar|
        files.each { |path, text| tar.add_file_simple("crosslint/#{path}", 0o755, text.bytesize) { |file| file.write(text) } }
      end
    end
  end
end
