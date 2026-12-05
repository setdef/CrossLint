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

        def path
          # The XDG specification says to read a relative XDG_CACHE_HOME as unset.
          xdg = env.fetch(variable, "")
          File.join(File.absolute_path?(xdg) ? xdg : File.join(home.call, ".cache"), "crosslint")
        end
      end
    end
  end
end
