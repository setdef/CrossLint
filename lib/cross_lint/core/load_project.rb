# frozen_string_literal: true

require_relative "load_project/checking"
require_relative "load_project/command_check"
require_relative "load_project/declare_artifacts"
require_relative "load_project/plugin_check"
require_relative "load_project/plugin_finder"

module CrossLint
  module Core
    class LoadProject
      include Checking

      # The names CrossLint keeps for commands it may add, as well as the
      # names of the commands it has: no plugin that adds commands has one,
      # so adding the command breaks no plugin.
      RESERVED = %w[version completion config plugin plugins list cache doctor explain fix self].freeze

      def initialize(configuration:, manifests:, crosslint_ruby:, shared_plugins:, helpers:, crosslint:, built_in: {}, steps: {}, reserved: [],
        reserved_flags: [], debug: nil
      )
        @debug = debug
        @configuration = configuration
        @crosslint = crosslint
        @manifests = manifests
        @crosslint_ruby = crosslint_ruby
        @helpers = helpers
        @shared_plugins = shared_plugins
        @built_in = built_in
        @steps = steps
        @commands = CommandCheck.new(reserved:, reserved_flags:)
      end

      # The plugins whose manifests are on disk, for a person who asks what
      # commands the project's plugins add: nothing is fetched, a shared
      # plugin not fetched yet is only listed, and no helper runs.
      def listed(start)
        root, configuration = configuration_at(start)
        finder = finder(root, configuration, fetching: false)
        loaded = [] #: Array[Plugin]
        unfetched = [] #: Array[ListedPlugin]
        configuration.plugins.each_with_index do |listing, index|
          found = finder.plugin(index, loaded)
          found ? loaded << found : unfetched << listing
        end
        # A command that no run could take is not listed.
        loaded.each do |found|
          once(found.manifest.commands, "command")
          @commands.call(found)
        end
        PluginListing.new(file: configuration.file, plugins: loaded, unfetched:)
      end

      def call(start)
        root, configuration = configuration_at(start)
        file = configuration.file
        raise Mistake.new("lists no plugin, so no check would run; list one with plugin NAME", place: Place.new(file:)) if configuration.plugins.empty?

        @debug&.write("project") { "#{root}, with #{file}" }
        SharedPlugin.refuse_secrets(configuration)
        plugins = declared(root, configuration, found(root, configuration))
        plugins.each { |plugin| PluginCheck.new(plugin:, plugins:, steps: @steps, commands: @commands).call }
        check_policy_settings(configuration, plugins)
        Project.new(root:, configuration:, plugins:)
      end

      private def configuration_at(start)
        root = @configuration.find_root(start)
        raise Mistake.no_configuration(@configuration.file, start) unless root

        [root, read_configuration(root)]
      end

      # A configuration this CrossLint is too old for is never read, since
      # its other lines may mean what this CrossLint can't know.
      private def read_configuration(root)
        @configuration.minimum(root)&.check(@crosslint)
        @configuration.read(root)
      end

      private def finder(root, configuration, fetching:)
        PluginFinder.new(root:, configuration:, manifests: @manifests, shared_plugins: @shared_plugins, built_in: @built_in, crosslint: @crosslint,
          fetching:)
      end

      private def found(root, configuration)
        finder = finder(root, configuration, fetching: true)
        configuration.plugins.each_index.with_object([]) do |index, loaded|
          # Only a finder that doesn't fetch finds no plugin.
          found = finder.plugin(index, loaded) #: Plugin
          @debug&.write("plugin") { finder.from(found) }
          loaded << found
        end
      end

      # Every plugin's artifacts before any policy is checked, since a
      # policy can apply to another plugin's.
      private def declared(root, configuration, plugins)
        declare = DeclareArtifacts.new(root:, file: configuration.file, crosslint_ruby: @crosslint_ruby, helpers: @helpers, debug: @debug)
        plugins.map do |plugin|
          check_setting_names(plugin)
          declare.call(plugin)
        end
      end

      # Each setting in the plugin's block is one its manifest declares.
      private def check_setting_names(plugin)
        declared = plugin.manifest.settings.map(&:name)
        plugin.listing.settings.each do |setting|
          name = setting.name
          fail_at(setting, Spelling.unknown("setting", name, declared, none: "plugin #{plugin.name} takes none")) unless declared.include?(name)
        end
      end

      private def check_policy_settings(configuration, plugins)
        settings = configuration.policies
        settings.each_with_index do |setting, index|
          name = setting.name
          first = settings.take(index).find { |other| other.name == name }
          fail_at(setting, "policy #{name.dump} is set twice; the first is on line #{first.place.line}") if first
          check_policy_setting(setting, plugins)
        end
      end

      private def check_policy_setting(setting, plugins)
        owner_name, _, name = setting.name.partition("/")
        fail_at(setting, "policy #{setting.name.dump} names no plugin; write it as PLUGIN/POLICY") if [owner_name, name].any?(&:empty?)
        owner = plugins.find { |plugin| plugin.name == owner_name }
        fail_at(setting, Spelling.unknown("plugin", owner_name, plugins.map(&:name))) unless owner
        manifest = owner.manifest
        policies = (manifest.policies + manifest.step_policies).map(&:name)
        fail_at(setting, Spelling.unknown("policy", name, policies, none: "#{owner.name} declares none")) unless policies.include?(name)
      end
    end
  end
end
