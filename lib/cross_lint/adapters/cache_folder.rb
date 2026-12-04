# frozen_string_literal: true

module CrossLint
  module Adapters
    module CacheFolder
      def self.for(env, windows:, home:)
        { true => Windows, false => Unix }.fetch(windows).new(env:, home:)
      end

      class Windows < Data.define(:env, :home)
        def variable = "LOCALAPPDATA"

        def path
          local = env.fetch(variable, "")
          File.join(local.empty? ? File.join(home.call, "AppData", "Local") : local, "crosslint", "cache")
        end
      end

      class Unix < Data.define(:env, :home)
        def variable = "XDG_CACHE_HOME"

        # An XDG_CACHE_HOME that isn't an absolute path is unset, as the
        # XDG specification says.
        def path
          xdg = env.fetch(variable, "")
          File.join(File.absolute_path?(xdg) ? xdg : File.join(home.call, ".cache"), "crosslint")
        end
      end
    end
  end
end
