# frozen_string_literal: true

require "test_helper"
require "open3"
require "rbconfig"

module CrossLint
  # CrossLint reads a project's names and text as UTF-8 whatever the
  # locale is, so what it prints and writes in the C locale is what it
  # prints and writes in a UTF-8 one. The folder, a file, its text, the
  # configuration, and the arguments all have non-ASCII characters here.
  class LocaleTest < Minitest::Test
    include TestHelper

    EXE = File.join(ROOT, "exe", "crosslint")

    def setup
      @base = Dir.mktmpdir("crosslint-locale")
      @project = File.join(@base, "café")
      repository_at(@project, {
        ".config/crosslint/config.kdl" => %(plugin ".config/crosslint/é-docs"\nplugin "debt"\n),
        ".config/crosslint/é-docs/plugin.kdl" => <<~KDL,
          artifact "doc" {
            primary "lib/{name}.md" regex=#"^# (?<title>.+)$"#
            name "{title}"
            piece "note" "lib/{name}.txt" regex="{title} noté"
          }
          helper "asks" command="sh" file="asks.sh"
          rule "asks" helper="asks"
          policy "noté" {
            applies-to "doc"
            rule "piece-exists" piece="note"
            rule "asks"
          }
        KDL
        ".config/crosslint/é-docs/asks.sh" => %(while read -r line; do echo '{"violations": [{"message": "répond"}]}'; done\n),
        "lib/é.md" => "# Crème\n",
        "lib/é.txt" => "Crème brûlée\n",
      })
    end

    def teardown
      FileUtils.remove_entry(@base)
    end

    def test_prints_and_writes_in_the_c_locale_what_it_does_in_a_utf_8_one
      utf8 = transcript("C.UTF-8")

      assert_equal "lib/é.md:1: Crème: no note in lib/é.txt (é-docs/noté)\nlib/é.md:1: Crème: répond (é-docs/noté)\n", utf8.first.first.gsub("\r\n", "\n")
      assert_equal utf8, transcript("C")
    end

    private def transcript(locale)
      debt = File.join(@project, ".config/crosslint/debt.tsv")
      FileUtils.rm_f(debt)
      [
        crosslint(locale, "check", "--debug", chdir: @project),
        crosslint(locale, "check", "--json", "-C", "café", chdir: @base),
        crosslint(locale, "chéck", chdir: @project),
        crosslint(locale, "debt", "update", "--project=#{@project}", chdir: @base),
        (File.file?(debt) && File.binread(debt)),
      ]
    end

    private def crosslint(locale, *argv, chdir:)
      # An -E in RUBYOPT would choose CrossLint's encoding for the locale.
      env = { "LC_ALL" => locale, "RUBYOPT" => ENV.fetch("RUBYOPT", "").gsub(/(?<!\S)-E\S*/, "") }
      out, err, status = Open3.capture3(env, RbConfig.ruby, EXE, *argv, stdin_data: "", chdir:, binmode: true)
      [out.force_encoding(Encoding::UTF_8), err.force_encoding(Encoding::UTF_8), status.exitstatus]
    end
  end
end
