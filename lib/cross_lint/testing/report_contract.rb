# frozen_string_literal: true

module CrossLint
  module Testing
    module ReportContract
      def test_reports_each_violation_in_order
        port = report_port
        port.write(result([violation("lib/b.rb", "no test file at test/b_test.rb"), violation("lib/a.rb", "no sig", :warning)]))

        assert_equal [["lib/b.rb", "no test file at test/b_test.rb", "tests", "has-test", :error], ["lib/a.rb", "no sig", "tests", "has-test", :warning]],
          reported.fetch(:findings)
      end

      def test_reports_each_notice_apart_from_the_findings
        port = report_port
        port.write(result([], notices: [Core::Notice.new(place: Core::Place.new(file: ".config/tests/plugin.kdl", nodes: [%(artifact "a")]), message: "no file matches")]))

        assert_empty reported.fetch(:findings)
        assert_equal [[%(.config/tests/plugin.kdl: artifact "a"), "no file matches"]], reported.fetch(:notices)
      end

      def test_reports_no_finding_and_no_summary_when_a_check_starts
        report_port.start([["ruby-file", 2]])

        assert_empty reported.fetch(:findings)
        assert_empty reported.fetch(:notices)
        assert_nil reported.fetch(:summary)
      end

      def test_reports_the_summary_unless_quiet_or_silent
        port = report_port
        port.write(result([]))

        assert_equal "checked 2 ruby-file artifacts: no violations", reported.fetch(:summary)
      end

      def test_reports_no_summary_when_quiet
        port = report_port
        port.write(result([violation("lib/a.rb", "no test")], verbosity: :quiet))

        assert_equal [1, nil], [reported.fetch(:findings).size, reported.fetch(:summary)]
      end

      def test_reports_nothing_when_silent
        port = report_port
        port.write(result([], verbosity: :silent))

        assert_empty reported.fetch(:findings)
        assert_empty reported.fetch(:notices)
        assert_empty reported.fetch(:faults)
        assert_nil reported.fetch(:summary)
      end

      def test_reports_each_paid_off_entry_apart_from_the_violations
        paid_off = Core::PaidOffEntry.new(plugin: "tests", policy: "has-test", artifact: "lib/b.rb", file: "debt.tsv", line: 2, message: "is paid off")
        port = report_port
        port.write(result([violation("lib/a.rb", "no test"), paid_off]))

        assert_equal [[["lib/a.rb", "no test", "tests", "has-test", :error]], [["lib/b.rb", "is paid off", "tests", "has-test"]]],
          [reported.fetch(:findings), reported.fetch(:paid_off)]
      end

      def test_reports_each_file_a_step_wrote_unless_silent
        port = report_port
        port.write(result([], wrote: ["wrote debt.tsv: 1 entry added, 0 removed"]))
        port.write(result([], verbosity: :silent, wrote: ["wrote other.tsv"]))

        assert_equal ["wrote debt.tsv: 1 entry added, 0 removed"], reported.fetch(:wrote)
      end

      def test_reports_each_fault_even_when_silent
        faults = [
          Core::Fault.new(plugin: "tests", rule: "names-class", artifact: "lib/a.rb", message: "raised RuntimeError: boom", trace: ["a.rb:1"]),
          Core::Fault.new(plugin: "other", rule: "uses-gem", artifact: nil, message: "requires rainbow", trace: []),
]
        port = report_port
        port.write(result([], verbosity: :silent, faults:))

        assert_equal [["tests", "names-class", "lib/a.rb", "raised RuntimeError: boom"], ["other", "uses-gem", nil, "requires rainbow"]],
          reported.fetch(:faults)
        assert_empty reported.fetch(:findings)
      end

      private def violation(path, message, severity = :error)
        Core::Violation.new(plugin: "tests", policy: "has-test", artifact: path, role: "ruby-file", message:, severity:, detail: nil)
      end

      private def result(findings, notices: [], verbosity: :normal, faults: [], wrote: [])
        summary = Core::Summary.new(kinds: [["ruby-file", 2]], faults: 0, errors: 0, warnings: 0, warnings_shown: true)
        Core::CheckResult.new(notices:, findings:, summary:, verbosity:, failed: false, faults:, wrote:)
      end
    end
  end
end
