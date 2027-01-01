# frozen_string_literal: true

require "digest"
require "fileutils"
require "json"
require "tmpdir"
require "uri"

# Writes the wheels that PyPI gets, one for each release archive in a folder
# (rake pypi:wheels). A wheel holds no app: it has the launcher in pypi/, and
# the URL, the size, and the SHA-256 of the one archive that it downloads.
#
#   ruby tasks/pypi_wheels.rb ARCHIVES_FOLDER WHEELS_FOLDER
class PypiWheels
  class Failure < StandardError; end

  # What a wheel needs to know of a platform: the +tag+ that has pip and uv
  # refuse older systems and others (see "Moving Fledge" in
  # docs/contributors/README.md), and the app's +program+ in the archive.
  Platform = Data.define(:tag, :program)

  PLATFORMS = {
    "macos-aarch64.tar.gz" => Platform.new("macosx_26_0_arm64", "CrossLint-arm64-darwin/crosslint"),
    "linux-x86_64.tar.gz" => Platform.new("manylinux_2_28_x86_64", "CrossLint-x86_64-linux/crosslint"),
    "windows-x86_64.zip" => Platform.new("win_amd64", "CrossLint-x64-mingw-ucrt/crosslint.exe"),
  }.freeze

  REPOSITORY = "https://github.com/setdef/CrossLint"
  ROOT = File.expand_path("..", __dir__)

  # The date of each file in a wheel, 1980-01-02, near the oldest that a zip
  # can have. With the time of the build, a rerun would write other bytes, and
  # PyPI takes each file name only once.
  DATED = { "SOURCE_DATE_EPOCH" => "315619200" }.freeze

  # A Markdown link's target. PyPI's page has no other page of the
  # repository beside it, and gives no heading an address.
  LINK = /(?<=\]\()(?!https?:)[^)\s]+/

  # +url+ is the folder that the wheels download their archives from.
  def initialize(version:, url: "#{REPOSITORY}/releases/download/v#{version}", run: method(:system))
    @version = version
    @url = url
    @run = run
  end

  def write(archives, wheels)
    found = Dir.glob("crosslint-#{@version}-*.{tar.gz,zip}", base: archives)
    raise Failure, "no archive of CrossLint #{@version} in #{archives}" if found.empty?

    found.sort.each { |name| build(File.join(archives, name), PLATFORMS.fetch(name.delete_prefix("crosslint-#{@version}-")), File.expand_path(wheels)) }
  end

  private def build(archive, platform, wheels)
    Dir.mktmpdir("crosslint-wheel") do |folder|
      FileUtils.mkdir(File.join(folder, "crosslint"))
      FileUtils.cp(File.join(ROOT, "LICENSE"), folder)
      FileUtils.cp(File.join(ROOT, "pypi/crosslint/__init__.py"), File.join(folder, "crosslint"))
      File.binwrite(File.join(folder, "pyproject.toml"), File.read(File.join(ROOT, "pypi/pyproject.toml")).sub(/^version = .*$/, %(version = "#{@version}")))
      File.binwrite(File.join(folder, "README.md"), page)
      File.binwrite(File.join(folder, "crosslint/release.json"), JSON.pretty_generate(release(archive, platform)))
      @run.call(DATED, "uv", "run", "--project", File.join(ROOT, "pypi"), "--locked", "uv", "build", "--wheel", "--no-build-isolation", "--out-dir", wheels,
        "--config-setting=--build-option=--plat-name=#{platform.tag}", folder) || raise(Failure, "uv built no wheel for #{platform.tag}")
    end
  end

  private def release(archive, platform)
    { version: @version, url: "#{@url}/#{File.basename(archive)}", size: File.size(archive), sha256: Digest::SHA256.file(archive).hexdigest, program: platform.program }
  end

  private def page
    File.read(File.join(ROOT, "README.md"), encoding: "UTF-8").gsub(LINK) { |link| URI.join("#{REPOSITORY}/blob/v#{@version}/README.md", link).to_s }
  end
end

if $PROGRAM_NAME == __FILE__
  version = File.read(File.join(PypiWheels::ROOT, "crosslint.usage.kdl"))[/^version "([^"]+)"$/, 1]
  PypiWheels.new(version:).write(*ARGV)
end
