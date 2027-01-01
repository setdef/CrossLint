# frozen_string_literal: true

require_relative "plugin_manifests_contract/read"
require_relative "plugin_manifests_contract/read_policies"
require_relative "plugin_manifests_contract/read_settings_commands_and_steps"
require_relative "plugin_manifests_contract/minimum"
require_relative "plugin_manifests_contract/exist"

module CrossLint
  module Testing
    module PluginManifestsContract
      include Read
      include ReadPolicies
      include ReadSettingsCommandsAndSteps
      include Minimum
      include Exist
    end
  end
end
