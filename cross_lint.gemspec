# frozen_string_literal: true

# CrossLint isn't published as a gem. This gemspec lists CrossLint's
# program and gems for Bundler, and for Fledge, which builds the app from
# it.
Gem::Specification.new do |spec|
  spec.name = "cross_lint"
  # The version crosslint.usage.kdl gives, read with a pattern so that
  # evaluating the gemspec loads no gem.
  spec.version = File.read(File.expand_path("crosslint.usage.kdl", __dir__))[/^version "([^"]+)"$/, 1]
  spec.authors = ["setdef"]
  spec.summary = "Check the rules that span files"
  spec.homepage = "https://github.com/setdef/CrossLint"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 4.1.0.a"

  # The built-in plugins' folders ship in the app beside lib/, each without
  # its test folder, whose fixtures are for the plugin's tests alone. The
  # other folders of plugins/ are shared plugins, which a project fetches
  # (CrossLint::App::BUILT_IN).
  spec.files = Dir.chdir(__dir__) do
    Dir["crosslint.usage.kdl", "exe/*", "lib/**/*.rb", "plugins/{angular,debt}/**/*", "LICENSE"].grep_v(%r{\Aplugins/[^/]+/test(/|\z)})
  end
  spec.bindir = "exe"
  spec.executables = ["crosslint"]
  spec.require_paths = ["lib"]

  # Exact, because CrossLint::Adapters::KDLDocument::Parser overrides a
  # private method of this gem. test/cross_lint/adapters/kdl_gem_internals_test.rb
  # says what to check before the version changes.
  spec.add_dependency "kdl", "= 2.2.0"
  # setdef's binding of kdl-rs, whose nodes and values know where they are
  # written. It isn't on rubygems.org: tasks/release_gems.rb fetches its
  # precompiled gems from its GitHub release into vendor/cache. Before its
  # 1.0.0, a minor release can break its API.
  spec.add_dependency "ferro-kdl", "~> 0.2.0"
end
