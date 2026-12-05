# frozen_string_literal: true

module CrossLint
  module Testing
    module DebtFilesContract
      module Write
        def test_writes_back_what_it_read_unchanged
          port = debt_files_port
          port.write(debt_root, "debt.tsv", Core::DebtFile.new(file: "debt.tsv", header: nil,
            entries: [Core::DebtEntry.fresh(rule: "tests/has-test", artifact: "lib/a.rb", comment: "later")]))
          read = port.read(debt_root, "debt.tsv")
          port.write(debt_root, "debt.tsv", read)

          assert_equal read, port.read(debt_root, "debt.tsv")
        end

        def test_reads_no_entries_from_a_file_it_wrote_with_none
          assert_empty empty_debt.entries
        end

        def test_keeps_the_header_of_a_file_with_no_entries
          refute_nil empty_debt.header
        end

        def test_makes_the_folder_of_a_file_it_writes
          port = debt_files_port
          port.write(debt_root, "new/folder/debt.tsv", Core::DebtFile.new(file: "new/folder/debt.tsv", header: nil,
            entries: [Core::DebtEntry.fresh(rule: "tests/has-test", artifact: "lib/a.rb")]))

          assert_equal ["lib/a.rb"], port.read(debt_root, "new/folder/debt.tsv").entries.map(&:artifact)
        end

        def test_says_a_file_it_wrote_exists
          assert kept_port.exist?(debt_root, "kept/debt.tsv")
        end

        def test_says_a_file_beside_one_it_wrote_doesnt_exist
          refute kept_port.exist?(debt_root, "kept/other.tsv")
        end

        def test_says_a_file_in_a_folder_it_never_wrote_to_doesnt_exist
          refute kept_port.exist?(debt_root, "elsewhere/debt.tsv")
        end

        # A file read back after it was written with no entries.
        private def empty_debt
          port = debt_files_port
          port.write(debt_root, "debt.tsv", Core::DebtFile.new(file: "debt.tsv", entries: [], header: nil))
          port.read(debt_root, "debt.tsv")
        end

        # A port that has written a file with no entries to "kept/debt.tsv".
        private def kept_port
          port = debt_files_port
          port.write(debt_root, "kept/debt.tsv", Core::DebtFile.new(file: "kept/debt.tsv", entries: [], header: nil))
          port
        end
      end
    end
  end
end
