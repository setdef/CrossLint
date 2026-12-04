# frozen_string_literal: true

require "json"

module CrossLint
  class Stamp < Data.define(:commit, :platform)
    # Fledge carries the project's folder into the app, build/ included,
    # and of build/ leaves out only dist/, where it writes the app.
    PATH = File.expand_path("../../build/stamp.json", File.dirname(__FILE__))

    UNSTAMPED = "no build stamped this copy with a commit or a platform"

    def self.load(path = PATH)
      return NONE unless File.file?(path)

      written = JSON.parse(File.read(path))
      new(commit: written.fetch("commit"), platform: written.fetch("platform"))
    end

    def write(path = PATH) = File.binwrite(path, "#{JSON.generate(to_h)}\n")

    def lines(bin, version)
      return ["#{bin} #{version}", UNSTAMPED] unless commit

      ["#{bin} #{version}+#{commit}", "built for #{platform}"]
    end

    NONE = new(commit: nil, platform: nil)
  end
end
