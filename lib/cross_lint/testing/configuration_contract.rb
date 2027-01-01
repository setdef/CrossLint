# frozen_string_literal: true

require_relative "configuration_contract/find_root"
require_relative "configuration_contract/read"
require_relative "configuration_contract/read_every_kind_of_line"
require_relative "configuration_contract/minimum"
require_relative "configuration_contract/plugin_names"
require_relative "configuration_contract/set_refs"
require_relative "configuration_contract/write"

module CrossLint
  module Testing
    module ConfigurationContract
      include FindRoot
      include Read
      include ReadEveryKindOfLine
      include Minimum
      include PluginNames
      include SetRefs
      include Write
    end
  end
end
