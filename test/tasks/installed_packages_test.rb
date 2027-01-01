# frozen_string_literal: true

require "test_helper"
require_relative "../../tasks/installed_packages"

# The check of the packages, with a tool of these tests' own, which copies
# a folder that stands for what a package installs, and a program in Ruby,
# which this test's Ruby runs, since Windows runs no script by its name.
class InstalledPackagesTest < Minitest::Test
  COPY = 'require "fileutils"; FileUtils.cp_r(File.join(ARGV[1], "."), ARGV[0])'
  PROGRAM = %($stdout.binmode\nputs "crosslint " + ARGV.join(" ")\nexit 1 if ARGV == ["check"]\n)
  RUN = lambda do |env, command, *words, **options|
    Open3.capture2e(env, *[RbConfig.ruby, command].uniq, *words, **options)
  end

  def setup
    @root = Dir.mktmpdir("installed-packages")
    write("App/crosslint", PROGRAM)
    write("App/app/NOTICES.txt", "notices")
    write("package-1/bin/crosslint", PROGRAM)
    write("package-1/app/crosslint", PROGRAM)
    write("package-1/app/app/NOTICES.txt", "notices")
  end

  def teardown = FileUtils.remove_entry(@root)

  def test_passes_a_package_whose_command_answers_as_the_app_does
    installed = []

    check { |name, command, env| installed << [name, File.basename(command), env.keys] }

    assert_equal [["copy", "crosslint", ["INSTALLED_IN"]]], installed
  end

  def test_fails_a_command_that_exits_with_another_status_than_the_app
    write("package-1/bin/crosslint", PROGRAM.sub("exit 1", "exit 0"))

    assert_includes failure, "crosslint check, installed with copy, exited with 0, and the app with 1"
  end

  def test_fails_a_command_that_prints_something_else_than_the_app
    write("package-1/bin/crosslint", PROGRAM.sub("puts ", "puts \"Hello, \" + "))

    assert_includes failure, "The first printed:\nHello, crosslint --version\n\nand the app:\ncrosslint --version\n"
  end

  def test_fails_a_package_that_lacks_a_file_of_the_app_and_names_the_file
    write("package-1/app/app/NOTICES.txt", "other notices")

    assert_equal "what copy installs lacks files of the app: app/NOTICES.txt", failure
  end

  def test_takes_a_file_under_another_name_for_the_apps
    File.rename(File.join(@root, "package-1/app/app/NOTICES.txt"), File.join(@root, "package-1/app/app/renamed.txt"))

    assert_silent { check }
  end

  def test_fails_when_a_package_is_missing
    FileUtils.remove_entry(File.join(@root, "package-1"))

    assert_match(/\Aexpected one package-\* in \S+, and found: \z/, failure)
  end

  def test_fails_with_what_the_tool_printed_when_it_cant_install
    assert_match(/exited with 3:\nno room\r?\n\z/, failure(script: 'puts "no room"; exit 3'))
  end

  private def write(path, text)
    file = File.join(@root, path)
    FileUtils.mkdir_p(File.dirname(file))
    File.binwrite(file, text)
  end

  private def failure(**) = assert_raises(InstalledPackages::Failure) { check(**) }.message

  private def check(script: COPY, &)
    tool = InstalledPackages::Tool.new(
      name: "copy", files: ["package-*"], env: -> (folder) { { "INSTALLED_IN" => folder } },
      steps: -> (folder, files) { [[RbConfig.ruby, "-e", script, folder, *files]] }, command: "bin/crosslint", app: "app"
    )
    InstalledPackages.new(packages: @root, program: File.join(@root, "App/crosslint"), tools: [tool], run: RUN).check(@root, [["--version"], ["check"]], &)
  end
end
