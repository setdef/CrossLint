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

      # Keeping a name before CrossLint adds its command breaks no plugin.
      RESERVED = %w[help version completion config plugin plugins list cache doctor explain fix self].freeze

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

      private def read_configuration(root)
        # A configuration this CrossLint is too old for is never read, since
        # its other lines may mean what this CrossLint can't know.
        @configuration.minimum(root)&.check(@crosslint)
        # Everything that reads a listing may print its URL in a mistake, so
        # a URL with a secret is refused before any of it does.
        @configuration.read(root).tap { |configuration| SharedPlugin.refuse_secrets(configuration) }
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

      private def declared(root, configuration, plugins)
        # Every plugin's artifacts are declared before any policy is
        # checked, since a policy can apply to another plugin's.
        declare = DeclareArtifacts.new(root:, file: configuration.file, crosslint_ruby: @crosslint_ruby, helpers: @helpers, debug: @debug)
        plugins.map do |plugin|
          check_setting_names(plugin)
          declare.call(plugin)
        end
      end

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
          raise Mistake.twice("policy #{name.dump} is set", again: setting, first:) if first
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
