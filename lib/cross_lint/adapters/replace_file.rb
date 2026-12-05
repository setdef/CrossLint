# frozen_string_literal: true

require "fileutils"
require "securerandom"

module CrossLint
  module Adapters
    module ReplaceFile
      def self.call(full, contents)
        temporary = File.join(File.dirname(full), ".crosslint-#{SecureRandom.hex}.tmp")
        begin
          File.binwrite(temporary, contents)
          File.chmod(File.stat(full).mode, temporary) if File.file?(full)
          File.rename(temporary, full)
        ensure
          FileUtils.rm_f(temporary)
        end
      end
    end
  end
end
