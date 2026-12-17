# frozen_string_literal: true

require "ferro/usage_lib"

module CrossLint
  module UsageSpec
    PATH = File.expand_path("../../crosslint.usage.kdl", File.dirname(__FILE__))

    def self.load(path = PATH) = Ferro::UsageLib::Spec.parse_file(path)

    def self.shipped = @shipped ||= load
  end
end
