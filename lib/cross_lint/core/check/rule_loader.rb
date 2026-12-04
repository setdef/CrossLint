# frozen_string_literal: true

require_relative "../built_in_rule"
require_relative "../helper_exchange"
require_relative "../helper_rule"
require_relative "../ruby_rule"

module CrossLint
  module Core
    class Check
      class RuleLoader
        def initialize(crosslint_ruby:, helpers:, files:, read:, debug: nil)
          @crosslint_ruby = crosslint_ruby
          @helpers = helpers
          @files = files
          @read = read
          @debug = debug
        end

        # A plugin stops at its first fault, and the rules it loaded before
        # it are never run, so they are dropped with it.
        def load(policies)
          loaded = {} #: Hash[[String, String], RubyRule | HelperRule]
          faults = [] #: Array[Fault]
          policies.group_by(&:first).each do |plugin, owned|
            loaded.merge!(rules(plugin, owned.map(&:last)))
          rescue RubyRule::Stopped => error
            faults << error.fault
          end
          [loaded, faults]
        end

        # Each plugin's files run in a namespace of the plugin's own.
        private def rules(plugin, policies)
          namespace = Module.new
          declarations = plugin.manifest.rules.to_h { |rule| [rule.name, rule] }
          call = -> (name, input) { call_helper(plugin, name, input) }
          names = policies.flat_map { |policy| policy.rules.map(&:name) }.uniq.reject { |name| BuiltInRule.named(name) }
          names.to_h do |name|
            declaration = declarations.fetch(name)
            helper = declaration.helper
            rule = if helper
              HelperRule.new(plugin:, name:, helper:, call:)
            else
              RubyRule.load(@crosslint_ruby, plugin, declaration, namespace, call, @files, @read)
            end
            [[plugin.name, name], rule]
          end
        end

        private def call_helper(plugin, name, input)
          unless plugin.manifest.helper?(name)
            raise PluginError, "called helper #{name.inspect}, which plugin #{plugin.name} doesn't declare"
          end

          HelperExchange.said(@debug, "#{plugin.name}/#{name}", input) { @helpers.call(plugin, name, input) }
        end
      end
    end
  end
end
