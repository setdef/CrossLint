# frozen_string_literal: true

# What differs between the environment a helper of the built app gets and
# the one the app was started with, each as `env` lists it
# (rake build:check:environment).
module HelperEnvironment
  # sh sets these itself.
  SHELL_SETS = %w[PWD OLDPWD SHLVL _].freeze

  # A line for each listing that `env` didn't write, and, when it wrote
  # both, for each variable whose value differs between them.
  def self.problems(started:, helper:)
    listings = { "sh" => variables(started), "the helper" => variables(helper) }
    unread = listings.select { |_, variables| variables.empty? }.map { |lister, _| "#{lister} listed no environment with env" }
    unread.empty? ? differences(*listings.values) : unread
  end

  private_class_method def self.differences(expected, seen)
    (expected.keys | seen.keys).reject { |name| expected[name] == seen[name] }
      .map { |name| "#{name}: started with #{expected[name].inspect}, the helper got #{seen[name].inspect}" }
  end

  # MSYS2's entries that start with "!" hold each drive's current folder.
  private_class_method def self.variables(listing)
    listing.lines(chomp: true).filter_map { |line| line.split("=", 2) if line.include?("=") && !line.start_with?("!") }.to_h.except(*SHELL_SETS)
  end
end
