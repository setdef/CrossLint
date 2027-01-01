# frozen_string_literal: true

require "test_helper"

module CrossLint
  class MemoryNgNudgeTest < Minitest::Test
    include Testing::NgNudgeContract

    def ng_nudge_root = File.expand_path("/app")

    def ng_nudge_port(files) = Adapters::MemoryNgNudge.new({ ng_nudge_root => files })

    def test_holds_no_project_unless_it_is_given_some
      port = Adapters::MemoryNgNudge.new

      assert_nil port.settings("/app")
      assert_empty port.extensions("/app")
    end
  end
end
