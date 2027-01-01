# frozen_string_literal: true

require_relative "../setting"

module CrossLint
  module Core
    class ListedPlugin < Data.define(:name, :ref, :path, :settings, :place)
      def self.local?(name) = name.start_with?(".", "/")

      def self.folder_of(name)
        cleaned = Pathname.new(name.sub(%r{\A/+}, "")).cleanpath.to_s
        (cleaned == ".") ? "" : cleaned
      end

      def initialize(name:, ref:, settings:, place:, path: nil) = super

      def plugin_name = path ? File.basename(path) : SharedPlugin.plugin_name(name)

      def kind
        return :local if ListedPlugin.local?(name)
        return :shared if name.start_with?("https://")

        :built_in
      end

      def shared?(shared_plugins) = kind == :shared || (kind == :built_in && shared_plugins.accepts?(name))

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
