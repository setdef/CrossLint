# frozen_string_literal: true

require "test_helper"
require_relative "../../tasks/pypi_wheels"

# What the wheels are built from, which a stand-in for uv reads in place of
# building them. rake build:check builds one and installs it.
class PypiWheelsTest < Minitest::Test
  def setup
    @archives = Dir.mktmpdir("pypi-wheels")
    @built = {}
    @builds = true
  end

  def teardown = FileUtils.remove_entry(@archives)

  def test_gives_each_archives_wheel_its_platform_and_the_archive_it_downloads
    archive("linux-x86_64.tar.gz", "linux")
    archive("macos-aarch64.tar.gz", "macos")
    archive("windows-x86_64.zip", "windows")

    write

    assert_equal(
      {
        "manylinux_2_28_x86_64" => described("linux-x86_64.tar.gz", "linux", "CrossLint-x86_64-linux/crosslint"),
        "macosx_26_0_arm64" => described("macos-aarch64.tar.gz", "macos", "CrossLint-arm64-darwin/crosslint"),
        "win_amd64" => described("windows-x86_64.zip", "windows", "CrossLint-x64-mingw-ucrt/crosslint.exe"),
      },
      @built.transform_values { JSON.parse(it.fetch("crosslint/release.json")) }
    )
  end

  def test_gives_a_wheel_the_launcher_the_license_and_the_version
    archive("windows-x86_64.zip", "windows")

    write

    files = @built.fetch("win_amd64")
    assert_includes files.fetch("pyproject.toml"), %(name = "crosslint"\nversion = "1.2.3"\n)
    assert_equal File.binread(File.join(ROOT, "LICENSE")), files.fetch("LICENSE")
    assert_equal File.binread(File.join(ROOT, "pypi/crosslint/__init__.py")), files.fetch("crosslint/__init__.py")
  end

  def test_gives_every_link_of_the_page_its_whole_address_at_the_releases_tag
    archive("windows-x86_64.zip", "windows")

    write

    page = @built.fetch("win_amd64").fetch("README.md").force_encoding("UTF-8")
    assert_includes page, "](https://github.com/setdef/CrossLint/blob/v1.2.3/docs/reference/cli.md)"
    assert_includes page, "](https://github.com/setdef/CrossLint/blob/v1.2.3/README.md#compatibility)"
    assert_empty page.scan(/\]\((?!https:)[^)]*\)/)
  end

  def test_dates_the_files_of_a_wheel_alike_in_every_build
    archive("windows-x86_64.zip", "windows")

    write

    assert_equal({ "SOURCE_DATE_EPOCH" => "315619200" }, @env)
  end

  def test_fails_where_there_is_no_archive_of_the_version
    File.binwrite(File.join(@archives, "crosslint-1.2.2-windows-x86_64.zip"), "")

    assert_equal "no archive of CrossLint 1.2.3 in #{@archives}", assert_raises(PypiWheels::Failure) { write }.message
  end

  def test_fails_when_uv_does
    archive("windows-x86_64.zip", "windows")
    @builds = false

    assert_equal "uv built no wheel for win_amd64", assert_raises(PypiWheels::Failure) { write }.message
  end

  private def archive(platform, text) = File.binwrite(File.join(@archives, "crosslint-1.2.3-#{platform}"), text)

  private def described(platform, text, program)
    {
"version" => "1.2.3",
"url" => "https://github.com/setdef/CrossLint/releases/download/v1.2.3/crosslint-1.2.3-#{platform}",
"size" => text.size,
"sha256" => Digest::SHA256.hexdigest(text),
"program" => program,
}
  end

  private def write = PypiWheels.new(version: "1.2.3", run: method(:uv)).write(@archives, @archives)

  private def uv(env, *words)
    @env = env
    folder = words.last
    files = Dir.glob("**/*", base: folder).select { File.file?(File.join(folder, it)) }
    @built[words.join(" ")[/--plat-name=(\S+)/, 1]] = files.to_h { [it, File.binread(File.join(folder, it))] }
    @builds
  end
end
