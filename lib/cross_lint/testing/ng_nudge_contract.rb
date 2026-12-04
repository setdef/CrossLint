# frozen_string_literal: true

module CrossLint
  module Testing
    module NgNudgeContract
      def test_reads_the_text_of_rc_json_as_it_is
        text = "{\r\n  \"srcDir\": \"café\"\r\n}"
        port = ng_nudge_port({ ".config/ng-nudge/rc.json" => text })

        assert_equal text, port.settings(ng_nudge_root)
      end

      def test_reads_no_text_when_there_is_no_rc_json
        port = ng_nudge_port({ ".config/ng-nudge/debt.tsv" => "Rule\tArtifact\tComment\n" })

        assert_nil port.settings(ng_nudge_root)
        assert_nil port.settings(File.join(ng_nudge_root, "elsewhere"))
      end

      def test_lists_the_files_ng_nudge_loads_in_the_order_of_folder_and_name
        files = %w[rules/b.rule.js artifacts/z.artifact.js rules/a.rule.js policies/p.policy.js artifacts/.hidden.artifact.js].to_h { |path| [".config/ng-nudge/#{path}", ""] }
        port = ng_nudge_port(files)

        assert_equal %w[artifacts/.hidden.artifact.js artifacts/z.artifact.js policies/p.policy.js rules/a.rule.js rules/b.rule.js].map { |path| ".config/ng-nudge/#{path}" },
          port.extensions(ng_nudge_root)
      end

      def test_lists_no_file_ng_nudge_does_not_load
        files = %w[rules/a.artifact.js rules/readme.md rules/sub/b.rule.js artifacts/a.rule.js policies/a.policy.json other/c.rule.js].to_h { |path| [".config/ng-nudge/#{path}", ""] }
        port = ng_nudge_port(files.merge("rules/d.rule.js" => "", "e.rule.js" => "", ".config/f.rule.js" => ""))

        assert_empty port.extensions(ng_nudge_root)
        assert_empty port.extensions(File.join(ng_nudge_root, "elsewhere"))
      end
    end
  end
end
