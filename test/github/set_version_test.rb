# frozen_string_literal: true

require "test_helper"

# .github/scripts/set-version.sh, run from a copy of the script in a
# folder of these tests' own, beside copies of the files it writes the
# version into.
class SetVersionTest < Minitest::Test
  SCRIPT = File.expand_path("../../.github/scripts/set-version.sh", __dir__)

  USAGE = %(name "CrossLint"\nbin "crosslint"\nversion "0.4.0"\nauthor "setdef"\n)
  LOCK = "PATH\n  remote: .\n  specs:\n    cross_lint (0.4.0)\n      kdl (= 2.2.0)\n\nCHECKSUMS\n  coercible (1.0.0) sha256=5081\n  " \
    "cross_lint (0.4.0)\n  csv (3.3.7) sha256=15a3\n"
  REFERENCE = "# `crosslint`\n- **Version:** 0.4.0\n- **Author:** setdef\n"

  def setup
    @root = Dir.mktmpdir("set-version")
    FileUtils.mkdir_p(File.join(@root, ".github/scripts"))
    FileUtils.mkdir_p(File.join(@root, "docs/reference"))
    FileUtils.cp(SCRIPT, File.join(@root, ".github/scripts"))
    write("crosslint.usage.kdl" => USAGE, "Gemfile.lock" => LOCK, "docs/reference/cli.md" => REFERENCE)
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_writes_the_version_into_the_usage_spec_the_lockfile_and_the_command_reference
    status, out, err = run_script("0.5.0")

    assert_equal [0, "set-version.sh: wrote 0.5.0 into crosslint.usage.kdl, Gemfile.lock, and docs/reference/cli.md\n", ""],
      [status.exitstatus, out, err]
    assert_equal [USAGE.sub("0.4.0", "0.5.0"), LOCK.gsub("cross_lint (0.4.0)", "cross_lint (0.5.0)"), REFERENCE.sub("0.4.0", "0.5.0")],
      files
  end

  def test_leaves_no_file_behind
    run_script("0.5.0")

    assert_equal [".github/scripts/set-version.sh", "Gemfile.lock", "crosslint.usage.kdl", "docs/reference/cli.md"], paths
  end

  def test_writes_a_version_from_1_0_0_on
    status, = run_script("1.0.0")

    assert_equal [0, %(version "1.0.0")], [status.exitstatus, File.read(File.join(@root, "crosslint.usage.kdl"))[/^version .*$/]]
  end

  def test_refuses_what_isnt_three_plain_numbers_and_changes_nothing
    %w[v0.5.0 0.5 0.05.0 0.5.0-rc.1 0.5.0.1].push("").each do |version|
      status, out, err = run_script(version)

      assert_equal [1, "", "set-version.sh: '#{version}' is not a version of three plain numbers, such as 0.5.0\n"], [status.exitstatus, out, err]
      assert_equal [USAGE, LOCK, REFERENCE], files
    end
  end

  def test_refuses_a_file_without_its_version_line_and_changes_nothing
    write("docs/reference/cli.md" => "# `crosslint`\n- **Author:** setdef\n")

    status, out, err = run_script("0.5.0")

    assert_equal [1, "", "set-version.sh: docs/reference/cli.md has no single line that gives the version\n"], [status.exitstatus, out, err]
    assert_equal [USAGE, LOCK], files.first(2)
  end

  def test_refuses_a_lockfile_without_crosslint
    write("Gemfile.lock" => "GEM\n  specs:\n    kdl (2.2.0)\n")

    status, _, err = run_script("0.5.0")

    assert_equal [1, "set-version.sh: Gemfile.lock has no line that gives the version\n", USAGE], [status.exitstatus, err, files.first]
  end

  def test_refuses_a_usage_spec_with_two_version_lines
    write("crosslint.usage.kdl" => %(#{USAGE}version "0.3.0"\n))

    status, _, err = run_script("0.5.0")

    assert_equal [1, "set-version.sh: crosslint.usage.kdl has no single line that gives the version\n"], [status.exitstatus, err]
    assert_equal [LOCK, REFERENCE], files.drop(1)
  end

  private def write(contents)
    contents.each { |path, text| File.binwrite(File.join(@root, path), text) }
  end

  private def files = ["crosslint.usage.kdl", "Gemfile.lock", "docs/reference/cli.md"].map { |path| File.binread(File.join(@root, path)) }

  private def paths = Dir.glob("**/*", File::FNM_DOTMATCH, base: @root).select { |path| File.file?(File.join(@root, path)) }.sort

  private def run_script(version)
    out, err, status = Open3.capture3("bash", File.join(@root, ".github/scripts/set-version.sh"), version)
    [status, out, err]
  end
end
