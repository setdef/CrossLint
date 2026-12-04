# frozen_string_literal: true

require "yaml"

# The flaky tests test/quarantine.yml lists, each keyed by its class and
# method, with the issue that tracks it and the reason it is quarantined.
# Every run of the tests leaves them out but rake test:quarantined's.
class Quarantine
  LIST = File.expand_path("../test/quarantine.yml", __dir__)

  def self.load(list = LIST) = new(YAML.safe_load_file(list) || {})

  attr_reader :entries

  def initialize(entries)
    @entries = entries
  end

  def empty? = entries.empty?

  # A module to prepend to a test class's singleton class, which leaves out
  # of the tests Minitest runs each one this quarantine lists.
  def leaving_out
    listed = entries
    Module.new do
      define_method(:runnable_methods) { super().reject { |test| listed.key?("#{name}##{test}") } }
    end
  end
end
