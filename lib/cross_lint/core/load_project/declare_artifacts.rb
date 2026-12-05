# frozen_string_literal: true

require_relative "../artifacts"
require_relative "../fault"
require_relative "../helper_exchange"
require_relative "../mistake"
require_relative "../place"
require_relative "../ruby_rule"
require_relative "../started_helpers"
require_relative "declare_artifacts/by_helper"
require_relative "declare_artifacts/in_ruby"

module CrossLint
  module Core
    class LoadProject
      class DeclareArtifacts
        # The place is set before the declarer's own initialize runs, so
        # that nothing a plugin's class does can leave it unset.
        def self.declarer(declaring, place)
          declarer = declaring.allocate
          declarer.instance_variable_set(:@crosslint_place, place)
          declarer
        end

        def initialize(root:, file:, crosslint_ruby:, helpers:, debug: nil)
          @in_ruby = InRuby.new(crosslint_ruby:)
          @by_helper = ByHelper.new(root:, file:, helpers:, debug:)
        end

        def call(plugin)
          manifest = plugin.manifest
          declared = declared(manifest, plugin)
          declared ? plugin.with(manifest: manifest.with(artifacts: manifest.artifacts + declared)) : plugin
        end

        private def declared(manifest, plugin)
          ruby = manifest.artifacts_ruby
          return @in_ruby.call(plugin, ruby) if ruby

          helper = manifest.artifacts_helper
          @by_helper.call(plugin, helper) if helper
        end
      end
    end
  end
end
