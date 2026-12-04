# frozen_string_literal: true

require "test_helper"

class StampTest < Minitest::Test
  cover "CrossLint::Stamp*"

  def test_reads_back_the_commit_and_platform_it_wrote
    Dir.mktmpdir("stamp") do |folder|
      path = File.join(folder, "stamp.json")
      CrossLint::Stamp.new(commit: "e83c516", platform: "linux-x86_64").write(path)

      assert_equal CrossLint::Stamp.new(commit: "e83c516", platform: "linux-x86_64"), CrossLint::Stamp.load(path)
    end
  end

  def test_is_none_where_no_build_wrote_one
    Dir.mktmpdir("stamp") do |folder|
      assert_same CrossLint::Stamp::NONE, CrossLint::Stamp.load(File.join(folder, "stamp.json"))
    end
  end

  def test_the_build_writes_it_in_the_build_folder_which_the_app_carries
    assert_equal File.join(ROOT, "build", "stamp.json"), CrossLint::Stamp::PATH
  end

  def test_puts_the_commit_on_the_version_as_build_metadata_and_names_the_platform
    stamp = CrossLint::Stamp.new(commit: "e83c516", platform: "linux-x86_64")

    assert_equal ["crosslint 0.5.0+e83c516", "built for linux-x86_64"], stamp.lines("crosslint", "0.5.0")
  end

  def test_says_no_build_stamped_a_copy_without_one
    assert_equal ["crosslint 0.5.0", "no build stamped this copy with a commit or a platform"], CrossLint::Stamp::NONE.lines("crosslint", "0.5.0")
  end
end
