# frozen_string_literal: true

require "test_helper"

# The cutter that rake check runs (rake cutter:lint) is the release that the
# workflows call. cutter lint 3.2.1 compares their pins with each other, and
# reports nothing when all of them pin another release than its own.
class CutterPinTest < Minitest::Test
  def test_pins_in_mise_toml_the_release_of_cutter_that_every_workflow_calls
    installed = File.read(File.join(ROOT, "mise.toml"))[%r{^\[tools\."github:setdef/Cutter"\]\nversion = "(.+)"$}, 1]
    called = Dir.glob(".github/workflows/*.{yml,yaml}", base: ROOT).sort.flat_map do |workflow|
      File.readlines(File.join(ROOT, workflow)).grep(%r{^\s*(?:- )?uses:\s*["']?setdef/Cutter/}i).map { [workflow, it[/# v(\S+)/, 1]] }
    end

    refute_nil installed
    refute_empty called
    assert_equal called.map { |workflow, _| [workflow, installed] }, called
  end
end
