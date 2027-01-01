# frozen_string_literal: true

require "test_helper"

module CrossLint
  # What the debt-files contract can't say of TSVDebtFiles#move: the bytes it
  # moves, and what it leaves when the system denies the move.
  class TSVDebtFilesMoveTest < Minitest::Test
    WINDOWS = RbConfig::CONFIG.fetch("host_os").match?(/mswin|mingw/)

    # Denies each File.rename in this thread while :crosslint_move_rename_denied
    # is set, as Windows denies one of a file another program has open.
    module DeniedRenames
      def rename(from, to)
        raise Errno::EACCES, "#{from}, #{to}" if Thread.current[:crosslint_move_rename_denied]

        super
      end
    end
    File.singleton_class.prepend(DeniedRenames)

    def setup
      @root = Dir.mktmpdir("crosslint")
    end

    def teardown
      FileUtils.rm_rf(@root)
    end

    def port = Adapters::TSVDebtFiles.new

    def test_moves_the_bytes_of_a_file_as_they_are_even_when_they_are_no_debt_file
      bytes = "Rule\tArtifact\r\n\"a\"\"\"\tb\r\nno final newline \xE9".b
      File.binwrite(File.join(@root, "old.tsv"), bytes)
      port.move(@root, "old.tsv", "new/debt.tsv")

      assert_equal [bytes, ["new"]], [File.binread(File.join(@root, "new/debt.tsv")), Dir.children(@root)]
      assert_equal ["debt.tsv"], Dir.children(File.join(@root, "new"))
    end

    def test_leaves_both_files_as_they_were_when_the_rename_is_denied
      write(@root, "old.tsv", "Rule\tArtifact\tComment\nr\ta\tnew\n")
      write(@root, "debt.tsv", "Rule\tArtifact\tComment\nr\ta\told\n")
      Thread.current[:crosslint_move_rename_denied] = true
      mistake = assert_raises(Core::Mistake) { port.move(@root, "old.tsv", "debt.tsv") }

      assert_equal ["old.tsv", "couldn't be moved to debt.tsv, since permission was denied; close any program that has either file open, and run again"],
        [mistake.location, mistake.message]
      assert_equal ["Rule\tArtifact\tComment\nr\ta\told\n", "Rule\tArtifact\tComment\nr\ta\tnew\n", ["debt.tsv", "old.tsv"]],
        [File.binread(File.join(@root, "debt.tsv")), File.binread(File.join(@root, "old.tsv")), Dir.children(@root).sort]
    ensure
      Thread.current[:crosslint_move_rename_denied] = nil
    end

    # Windows denies moving a file Ruby has open, and macOS and Linux move
    # it. Either way the file is in one place only.
    def test_moves_a_file_another_handle_has_open_or_leaves_it_where_it_was_on_windows
      write(@root, "old.tsv", "Rule\tArtifact\tComment\n")
      File.open(File.join(@root, "old.tsv"), "rb") do
        if WINDOWS
          assert_raises(Core::Mistake) { port.move(@root, "old.tsv", "debt.tsv") }
        else
          port.move(@root, "old.tsv", "debt.tsv")
        end
      end

      assert_equal [WINDOWS ? "old.tsv" : "debt.tsv"], Dir.children(@root)
    end
  end
end
