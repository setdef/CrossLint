# frozen_string_literal: true

require "minitest"
require_relative "core"

module CrossLint
  module Testing
    NOWHERE = Core::Place.new(file: "nowhere", line: 0)

    def self.placeless(value)
      case value
      when Core::Place then NOWHERE
      when Array then value.map { |each| placeless(each) }
      when Data then value.with(**value.to_h.transform_values { |each| placeless(each) })
      else value
      end
    end
  end
end

require_relative "testing/configuration_contract"
require_relative "testing/plugin_manifests_contract"
require_relative "testing/project_files_contract"
require_relative "testing/crosslint_ruby_contract"
require_relative "testing/helpers_contract"
require_relative "testing/debug_output_contract"
require_relative "testing/report_contract"
require_relative "testing/debt_files_contract"
require_relative "testing/shared_plugins_contract"
require_relative "testing/ng_nudge_contract"
require_relative "testing/javascript_contract"
