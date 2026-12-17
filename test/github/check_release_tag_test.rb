# frozen_string_literal: true

require "test_helper"

# .github/scripts/check-release-tag.sh, run from copies of it and of
# spec-version.sh in a folder of these tests' own, beside a
# crosslint.usage.kdl.
class CheckReleaseTagTest < Minitest::Test
  SCRIPTS = %w[check-release-tag.sh spec-version.sh].freeze

  def setup
    @root = Dir.mktmpdir("check-release-tag")
    FileUtils.mkdir_p(File.join(@root, ".github/scripts"))
    SCRIPTS.each { |script| FileUtils.cp(File.expand_path("../../.github/scripts/#{script}", __dir__), File.join(@root, ".github/scripts")) }
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_accepts_the_tag_of_the_version_in_the_usage_spec
    %w[0.5.0 1.0.0 1.10.20 12.0.3].each do |version|
      status, out, err = run_script("v#{version}", version)

      assert_equal [0, "check-release-tag.sh: v#{version} matches crosslint.usage.kdl\n", ""], [status.exitstatus, out, err]
    end
  end

  def test_refuses_a_tag_of_another_version
    status, out, err = run_script("v1.0.1", "1.0.0")

    assert_equal [1, "", "check-release-tag.sh: tag 'v1.0.1' is not 'v1.0.0', the version in crosslint.usage.kdl\n"], [status.exitstatus, out, err]
  end

  def test_refuses_a_tag_without_the_v
    status, _, err = run_script("1.0.0", "1.0.0")

    assert_equal [1, "check-release-tag.sh: tag '1.0.0' is not 'v1.0.0', the version in crosslint.usage.kdl\n"], [status.exitstatus, err]
  end

  def test_refuses_a_version_that_isnt_three_plain_integers
    %w[1.0 01.0.0 1.0.00 1.0.0-rc.1 1.0.0+7 1.0.0.1].each do |version|
      status, out, err = run_script("v#{version}", version)

      assert_equal [1, "", "check-release-tag.sh: version '#{version}' in crosslint.usage.kdl is not three plain integers, such as 1.0.0\n"],
        [status.exitstatus, out, err]
    end
  end

  private def run_script(tag, version)
    File.write(File.join(@root, "crosslint.usage.kdl"), %(name "CrossLint"\nversion "#{version}"\n))
    out, err, status = Open3.capture3("bash", File.join(@root, ".github/scripts/check-release-tag.sh"), tag)
    [status, out, err]
  end
end
