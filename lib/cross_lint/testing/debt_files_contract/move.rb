# frozen_string_literal: true

module CrossLint
  module Testing
    module DebtFilesContract
      module Move
        def test_reads_a_moved_file_as_its_new_path
          port, = moved_port

          assert_equal "new/folder/debt.tsv", port.read(debt_root, "new/folder/debt.tsv").file
        end

        def test_moves_a_file_with_its_header_as_it_was
          port, before = moved_port

          assert_equal before.header, port.read(debt_root, "new/folder/debt.tsv").header
        end

        def test_moves_a_file_with_every_entry_as_it_was
          port, before = moved_port

          assert_equal before.entries, port.read(debt_root, "new/folder/debt.tsv").entries
        end

        def test_leaves_no_file_where_a_moved_file_was
          port, = moved_port

          refute port.exist?(debt_root, "old/debt.tsv")
        end

        def test_reads_no_entries_where_a_moved_file_was
          port, = moved_port

          assert_empty port.read(debt_root, "old/debt.tsv").entries
        end

        def test_moves_a_file_over_the_file_at_its_new_path
          port = debt_files_port
          port.write(debt_root, "a.tsv", Core::DebtFile.new(file: "a.tsv", entries: [Core::DebtEntry.fresh(rule: "r", artifact: "new")], header: nil))
          port.write(debt_root, "b.tsv", Core::DebtFile.new(file: "b.tsv", entries: [Core::DebtEntry.fresh(rule: "r", artifact: "old")], header: nil))
          port.move(debt_root, "a.tsv", "b.tsv")

          assert_equal ["new"], port.read(debt_root, "b.tsv").entries.map(&:artifact)
        end

        def test_names_the_file_it_is_asked_to_move_when_there_is_none
          mistake = assert_raises(Core::Mistake) { debt_files_port.move(debt_root, "missing.tsv", "debt.tsv") }

          assert_equal ["missing.tsv", "doesn't exist"], [mistake.file, mistake.message]
        end

        def test_makes_no_file_at_the_new_path_when_there_is_none_to_move
          port = debt_files_port
          assert_raises(Core::Mistake) { port.move(debt_root, "missing.tsv", "debt.tsv") }

          refute port.exist?(debt_root, "debt.tsv")
        end

        # A port that has moved "old/debt.tsv" to "new/folder/debt.tsv", and
        # the file it read at the old path before the move.
        private def moved_port
          port = debt_files_port
          entries = [
            Core::DebtEntry.fresh(rule: "spec-exists", artifact: "app/card", comment: "later, \"quoted\"\twith a tab"),
            Core::DebtEntry.fresh(rule: "tests/has-test", artifact: "lib/a.rb", detail: "name"),
]
          port.write(debt_root, "old/debt.tsv", Core::DebtFile.new(file: "old/debt.tsv", entries:, header: nil))
          before = port.read(debt_root, "old/debt.tsv")
          port.move(debt_root, "old/debt.tsv", "new/folder/debt.tsv")
          [port, before]
        end
      end
    end
  end
end
