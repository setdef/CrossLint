# frozen_string_literal: true

require_relative "../core"

module CrossLint
  module Adapters
    class FileCrossLintRuby
      def load(plugin, file, place, namespace)
        path = File.expand_path(file, plugin.folder)
        raise Core::Mistake.new("no file #{file.dump} in the plugin's folder", place:) unless File.file?(path)

        # Kernel's, which this method's name hides.
        Kernel.load(path, namespace)
      end
    end
  end
end
