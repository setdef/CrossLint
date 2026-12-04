# frozen_string_literal: true

require "test_helper"
require "json"

# What the Angular plugin's package.json says about Node: the oldest
# release line it runs on, which its JavaScript is type-checked against.
class AngularPackageTest < Minitest::Test
  PACKAGE = JSON.parse(File.read(File.join(__dir__, "..", "package.json")))

  def test_types_its_javascript_against_the_oldest_node_it_supports
    oldest = PACKAGE.dig("engines", "node")[/\d+/]

    assert_match(/\A>=\d+\z/, PACKAGE.dig("engines", "node"))
    assert_match(/\A#{oldest}\.\d+\.\d+\z/, PACKAGE.dig("devDependencies", "@types/node"))
  end
end
