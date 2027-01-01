# frozen_string_literal: true

require "test_helper"
require_relative "../../tasks/public_ruby"

module CrossLint
  # Which of CrossLint's constants other code can reach, such as a helper on
  # CrossLint's Ruby: those the public signatures declare, and no other.
  class PublicNamesTest < Minitest::Test
    def test_other_code_reaches_exactly_the_constants_the_public_signatures_declare
      assert_equal PublicRuby.names(ROOT), reachable("CrossLint", CrossLint).sort
    end

    def test_a_constant_added_later_is_private
      CrossLint.const_set(:AddedLater, Class.new)
      error = assert_raises(NameError) { TOPLEVEL_BINDING.eval("CrossLint::AddedLater") }

      assert_equal "private constant CrossLint::AddedLater referenced", error.message
    ensure
      CrossLint.__send__(:remove_const, :AddedLater)
    end

    private def reachable(name, namespace)
      inside = namespace.constants(false).flat_map do |constant|
        value = namespace.const_get(constant)
        full = "#{name}::#{constant}"
        value.is_a?(Module) ? reachable(full, value) : [full]
      end
      [name, *inside]
    end
  end
end
