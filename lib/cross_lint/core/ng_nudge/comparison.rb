# frozen_string_literal: true

require_relative "../javascript_error"
require_relative "../../mistake"
require_relative "differences"

module CrossLint
  module Core
    module NgNudge
      class Comparison
        PACKAGES = ["node_modules/@overthetopmarketing/ng-nudge", ""].freeze

        WHY = "node-glob also returns folders, ignores case on macOS and Windows, finds files Git ignores, and follows a symlinked folder, which CrossLint doesn't"

        def initialize(javascript:, project_files:)
          @javascript = javascript
          @project_files = project_files
        end

        def notes(root, converted)
          src_dir = converted.src_dir
          roles = converted.roles
          found = @javascript.glob(root, src_dir, roles.map(&:glob).uniq, PACKAGES)
          return ["couldn't compare the files node-glob finds with the files CrossLint finds, since the project has no glob package"] unless found

          files = @project_files.files(root)
          lines = roles.flat_map do |role|
            Differences.new(role: role.name, src_dir:).lines(found.fetch(role.glob), Differences.found(files, src_dir, role.files))
          end
          lines.empty? ? lines : [*lines, WHY]
        rescue JavaScriptError, Mistake => error
          ["couldn't compare the files node-glob finds with the files CrossLint finds: #{error.message}"]
        end
      end
    end
  end
end
