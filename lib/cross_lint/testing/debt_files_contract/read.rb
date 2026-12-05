# frozen_string_literal: true

module CrossLint
  module Testing
    module DebtFilesContract
      module Read
        def test_reads_a_file_that_doesnt_exist_as_the_path_it_is_given
          assert_equal "missing/debt.tsv", missing_debt.file
        end

        def test_reads_no_entries_from_a_file_that_doesnt_exist
          assert_empty missing_debt.entries
        end

        def test_reads_no_header_from_a_file_that_doesnt_exist
          assert_nil missing_debt.header
        end

        def test_reads_a_file_it_wrote_as_the_path_it_is_given
          assert_equal "debt.tsv", written_debt.file
        end

        def test_reads_back_each_entry_it_wrote_in_order
          assert_equal written_entries.map { |entry| entry_fields(entry) }, written_debt.entries.map { |entry| entry_fields(entry) }
        end

        def test_reads_the_first_entry_on_line_2
          assert_equal 2, written_debt.entries.fetch(0).line
        end

        def test_reads_each_entry_on_a_later_line_than_the_entry_before
          lines = written_debt.entries.map(&:line)

          assert_equal lines.sort, lines.uniq
        end

        def test_reads_each_entry_with_its_source
          assert written_debt.entries.all?(&:source)
        end

        def test_reads_a_header_from_a_file_it_wrote
          refute_nil written_debt.header
        end

        def test_names_the_file_and_line_of_a_mistake
          mistake = assert_raises(Core::Mistake) { debt_files_port(broken: "debt.tsv").read(debt_root, "debt.tsv") }

          assert_equal ["debt.tsv", 3], [mistake.file, mistake.line]
        end

        private def missing_debt = debt_files_port.read(debt_root, "missing/debt.tsv")

        # Entries whose fields have tabs, quotes, line endings, text beyond
        # ASCII, and a detail.
        private def written_entries
          [
            Core::DebtEntry.fresh(rule: "tests/has-test", artifact: "lib/b.rb", comment: "a\ttab, a \"quote\",\r\nand lines"),
            Core::DebtEntry.fresh(rule: "has-test", artifact: "lib/a.rb", detail: "name\twith a tab"),
            Core::DebtEntry.fresh(rule: "tests/has-test", artifact: "lib/café.rb", comment: "café"),
]
        end

        # The file read back after `written_entries` are written to it.
        private def written_debt
          port = debt_files_port
          port.write(debt_root, "debt.tsv", Core::DebtFile.new(file: "debt.tsv", entries: written_entries, header: nil))
          port.read(debt_root, "debt.tsv")
        end

        private def entry_fields(entry) = [entry.rule, entry.artifact, entry.comment, entry.detail]
      end
    end
  end
end
