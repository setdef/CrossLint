# frozen_string_literal: true

require "fileutils"
require "json"
require "net/http"
require "rubygems/package"
require "zlib"

# Chooses what npm gets of the packages that Fledge wrote: the package of each
# platform that npm has already, and the main package, crosslint, which then
# lists no other. npm lets a workflow publish only a package it has, and Cutter
# publishes nothing of a release when one package can't go out, so without
# this, one platform that npm lacks would hold back every other.
#
#   ruby tasks/npm_packages.rb BUILT_FOLDER CHOSEN_FOLDER
class NpmPackages
  class Failure < StandardError; end

  MAIN = "crosslint"
  MANIFEST = "package/package.json"
  TIMEOUTS = { open_timeout: 10, read_timeout: 30 }.freeze

  def initialize(registry: "https://registry.npmjs.org", log: $stderr)
    @registry = registry
    @log = log
  end

  def choose(built, chosen)
    main = Dir[File.join(built, "#{MAIN}-[0-9]*.tgz")].first || raise(Failure, "no main package in #{built}")
    manifest = JSON.parse(entries(main).assoc(MANIFEST).last)
    platforms = manifest.fetch("optionalDependencies")
    kept = platforms.slice(*on_npm(manifest.fetch("version"), platforms.keys))
    FileUtils.mkdir_p(chosen)
    kept.each { |name, version| FileUtils.cp(File.join(built, "#{name}-#{version}.tgz"), chosen) }
    return FileUtils.cp(main, chosen) if kept == platforms

    write(File.join(chosen, File.basename(main)), main, JSON.pretty_generate(manifest.merge("optionalDependencies" => kept)))
  end

  # The platforms of the main package. Once npm has its version, they are those
  # it lists there: npm takes a version only once, so a rerun has to write the
  # same bytes, even if npm got another platform's package since.
  private def on_npm(version, names)
    published = ask("#{MAIN}/#{version}")
    return JSON.parse(published).fetch("optionalDependencies").keys if published

    kept, lacking = names.partition { |name| ask(name) }
    raise Failure, "npm has none of #{lacking.join(', ')}" if kept.empty?

    lacking.each { |name| @log.puts "npm lacks #{name}, so this release leaves it out" }
    kept
  end

  # What npm answers for a package, or for one version of it, or nil when npm
  # lacks it.
  private def ask(path)
    uri = URI("#{@registry}/#{path}")
    @log.puts "Asking npm for #{uri}"
    answer = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", **TIMEOUTS) { |http| http.get(uri.path) }
    case answer
    when Net::HTTPOK then answer.body
    when Net::HTTPNotFound then nil
    else raise Failure, "npm answered #{answer.code} to #{uri}"
    end
  rescue SystemCallError, SocketError, IOError, Timeout::Error, OpenSSL::SSL::SSLError => error
    raise Failure, "can't ask npm for #{uri}: #{error.message}"
  end

  # RubyGems gives each file one fixed date, so the same files make the same
  # archive.
  private def write(path, main, manifest)
    Zlib::GzipWriter.open(path) do |gzip|
      gzip.mtime = 1
      Gem::Package::TarWriter.new(gzip) do |tar|
        entries(main).each do |name, mode, text|
          text = manifest if name == MANIFEST
          tar.add_file_simple(name, mode, text.bytesize) { |file| file.write(text) }
        end
      end
    end
  end

  # The name, the mode, and the bytes of each file in a package.
  private def entries(package)
    Zlib::GzipReader.open(package) { |gzip| Gem::Package::TarReader.new(gzip).map { |entry| [entry.full_name, entry.header.mode, entry.read.to_s] } }
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    NpmPackages.new.choose(*ARGV)
  rescue NpmPackages::Failure => failure
    abort "tasks/npm_packages.rb: #{failure.message}"
  end
end
