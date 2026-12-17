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

  # setdef's binding of kdl-rs, whose nodes and values know where they are
  # written. It isn't on rubygems.org: tasks/release_gems.rb fetches its
  # precompiled gems from its GitHub release into vendor/cache. Before its
  # 1.0.0, a minor release can break its API.
  spec.add_dependency "ferro-kdl", "~> 0.6.0"

  # setdef's binding of usage-lib, the library behind the usage CLI, which
  # reads crosslint.usage.kdl and parses the command line by it. It isn't
  # on rubygems.org either, and tasks/release_gems.rb fetches it as it does
  # ferro-kdl. Before its 1.0.0, a minor release can break its API.
  spec.add_dependency "ferro-usage_lib", "~> 0.12.0"
end
