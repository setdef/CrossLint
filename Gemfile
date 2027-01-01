# frozen_string_literal: true

source "https://rubygems.org"

# CrossLint's gems, from cross_lint.gemspec.
gemspec

# On Windows, CrossLint puts each helper in a job object through fiddle,
# which Ruby 4.1 has as a bundled gem rather than in its standard
# library, so the app carries it there. Elsewhere only the tests load it,
# to call the C library through it as the app calls kernel32.dll, so the
# app leaves it out with the test group. A gemspec can't ask for a gem on
# one platform alone, and Bundler warns at every command about a gem the
# Gemfile lists twice. Bundler doesn't lock a gem's group, so
# Gemfile.lock is the same on every system.
gem "fiddle", "~> 1.1", group: Gem.win_platform? ? :default : :test

# For contributors only. The Fledge build leaves these groups out of the
# app (Rakefile, build), and Fledge has a separate bundle, in build/, so
# the app doesn't carry it.
group :development do
  gem "rake", "~> 13.4"
end

group :test do
  gem "minitest", "~> 6.1"
  gem "simplecov", "~> 1.3"
  # rbs validate, and RBS's runtime type checker (rake test:rbs).
  gem "rbs", "~> 4.2"
end

# The checks that only CI's Linux job runs, so the macOS and Windows jobs,
# which run the tests, leave this group out (BUNDLE_WITHOUT). Steep needs
# ffi, which has no build for Ruby 4.1 and compiles on install.
group :check do
  # Steep checks lib/ against sig/ (rake steep).
  gem "steep", "~> 2.1"
  # RuboCop checks the style of the Ruby files with the baseline in
  # .config/rubocop/ruby_quality.yml (rake rubocop).
  gem "rubocop", "~> 1.91"
  # RubyCritic runs Flay, Flog, and Reek over exe/, lib/, and sig/, and
  # fails below the minimum score in .rubycritic.yml (rake rubycritic).
  gem "rubycritic", "~> 5.0"
  # RDoculous builds the documentation site, which stops at a broken link
  # (rake site). docs.yml pins the same version: change them together.
  gem "rdoculous", "1.0.0"
end
