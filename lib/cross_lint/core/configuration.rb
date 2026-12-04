# frozen_string_literal: true

module CrossLint
  module Core
    class Setting < Data.define(:name, :arguments, :properties, :children, :place)
      def line = place.line
    end

    class ListedPlugin < Data.define(:name, :ref, :path, :settings, :place)
      def initialize(name:, ref:, settings:, place:, path: nil) = super

      # What the plugin is called: its repository's name, or, when it is
      # listed from a folder of the repository, the folder's.
      def plugin_name = path ? File.basename(path) : SharedPlugin.plugin_name(name)

      def kind
        return :local if name.start_with?(".", "/")
        return :shared if name.start_with?("https://")

        :built_in
      end

      def shared?(shared_plugins) = kind == :shared || (kind == :built_in && shared_plugins.accepts?(name))

      # The plugin as a person reads it in a message: its URL, and its
      # folder when it has one.
      def shown = path ? "#{name} (#{path})" : name
    end

    class PolicySetting < Data.define(:name, :enabled, :severity, :place)
      def off? = enabled == false
    end

    class Configuration < Data.define(:file, :plugins, :policies, :warnings, :verbosity)
      def policy_setting(plugin, policy) = policies.find { |setting| setting.name == "#{plugin}/#{policy}" }

      def off?(plugin, policy) = !!policy_setting(plugin, policy)&.off?
    end
  end
end
