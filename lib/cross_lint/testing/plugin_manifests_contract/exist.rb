# frozen_string_literal: true

module CrossLint
  module Testing
    module PluginManifestsContract
      module Exist
        def test_says_a_folder_with_a_manifest_has_one
          assert manifests_port(example: ["plugins/signatures"]).exist?(base, "plugins/signatures")
        end

        def test_says_a_folder_with_no_manifest_has_none
          refute manifests_port(example: ["plugins/signatures"]).exist?(base, "plugins/other")
        end

        def test_says_a_folder_with_a_manifest_it_cant_read_has_one
          assert manifests_port(broken: ["plugins/broken"]).exist?(base, "plugins/broken")
        end
      end
    end
  end
end
