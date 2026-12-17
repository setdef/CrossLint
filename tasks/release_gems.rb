# frozen_string_literal: true

# Puts the .gem files of the gems that only a GitHub release holds into
# vendor/cache, where Bundler finds them. ferro-kdl and ferro-usage_lib
# are two: their releases on GitHub carry a precompiled gem for each
# platform and a source gem, and rubygems.org has none. Gemfile.lock's
# CHECKSUMS lists each file with the SHA-256 the release's SHA256SUMS
# gives. Bundler installs one file of each gem, the one that matches
# Gem::Platform.local best, so the script picks that file the way Bundler
# does and fetches it when vendor/cache lacks it, or holds it with another
# SHA-256, and the source gem the same way, which Bundler reads too. It
# refuses a file whose SHA-256 differs from the lock's. Bundler checks the
# file against the lock again as it installs it.
#
#   ruby tasks/release_gems.rb
#
# tasks/setup.rb and .github/scripts/build-archive.sh run it before
# bundle install. It says on standard error which URL it is about to
# fetch, leaving out any user name, password, query, and fragment (the URL
# a release redirects to holds signed tokens in its query), and gives each
# request a time limit.

require "digest"
require "fileutils"
require "net/http"
require "openssl"
require "timeout"

class ReleaseGems
  # The download URL of each such gem's files, by the gem's name, for a
  # version and a file name.
  RELEASES = {
    "ferro-kdl" => "https://github.com/setdef/Ferro/releases/download/ferro-kdl/v%<version>s/%<file>s",
    "ferro-usage_lib" => "https://github.com/setdef/Ferro/releases/download/ferro-usage_lib/v%<version>s/%<file>s",
  }.freeze

  # A line of the lock's CHECKSUMS: the gem's name, its version with its
  # platform, and its SHA-256 where the lock has one.
  CHECKSUM = /^  (\S+) \(([^)]+)\)(?: sha256=(\h{64}))?$/

  CACHE = "vendor/cache"

  # Why the script stopped.
  class Failed < StandardError; end

  # Fetches a URL's body, following redirects, as GitHub's release
  # downloads redirect to its storage.
  class Download
    REDIRECTS = 5

    # Seconds to wait for a connection, and for each read.
    OPEN = 10
    READ = 60

    # Seconds for the whole download, redirects included: a server that
    # sends a little at a time never lets a read time out.
    TOTAL = 300

    # `http` is what starts each request, as Net::HTTP does.
    def initialize(err: $stderr, total: TOTAL, http: Net::HTTP)
      @err = err
      @total = total
      @http = http
    end

    def call(url) = Timeout.timeout(@total, Failed, "#{shown(url)} wasn't all there after #{@total} seconds") { get(url, REDIRECTS) }

    private def get(url, redirects)
      uri = URI(url)
      response = @http.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: OPEN, read_timeout: READ) do |http|
        http.get(uri.request_uri)
      end
      case response
      when Net::HTTPSuccess then response.body
      when Net::HTTPRedirection then redirect(url, response["location"], redirects)
      else raise Failed, "#{shown(url)} answered #{response.code} #{response.message}"
      end
    rescue SystemCallError, IOError, SocketError, Net::OpenTimeout, Net::ReadTimeout, OpenSSL::SSL::SSLError => error
      raise Failed, "couldn't fetch #{shown(url)}: #{error.message}"
    end

    private def redirect(url, location, redirects)
      raise Failed, "#{shown(url)} redirects without saying where to" unless location
      raise Failed, "#{shown(url)} redirects more than #{REDIRECTS} times" if redirects.zero?

      target = URI.join(url, location).to_s
      # The SHA-256 would catch a changed file, but a download that leaves
      # https is one the script never says it started.
      raise Failed, "#{shown(url)} redirects to #{shown(target)}, which isn't https" if url.start_with?("https:") && !target.start_with?("https:")

      @err.puts "tasks/release_gems.rb: fetching #{shown(target)}"
      get(target, redirects - 1)
    end

    # The URL as standard error shows it. GitHub redirects a release
    # download to a storage URL whose query holds signed, short-lived
    # tokens, so the host and path stay and the query and fragment go. A
    # user name and password go too, since a redirect may hold one.
    private def shown(url)
      uri = URI(url)
      uri.user = nil
      uri.password = nil
      uri.query = nil
      uri.fragment = nil
      uri.to_s
    end
  end

  # A line of the lock's CHECKSUMS for a gem that a release holds: the
  # file's name, its version and platform, and its SHA-256.
  Listed = Struct.new(:name, :release, :sha) do
    def platform = Gem::Platform.new(release.partition("-").last)

    def file = "#{name}-#{release}.gem"
  end

  # `platform` is the one Bundler installs for: Gem::Platform.local, which
  # Bundler.local_platform gives.
  def initialize(root:, platform: Gem::Platform.local, err: $stderr, fetch: Download.new(err:))
    @root = root
    @platform = platform
    @fetch = fetch
    @err = err
  end

  # Fetches what vendor/cache lacks, and gives the exit status for the
  # script.
  def call
    wanted.each { |file, url, sha| place(file, url, sha) }
    0
  rescue Failed => failed
    @err.puts "tasks/release_gems.rb: #{failed.message}"
    1
  end

  # The line of the lock's CHECKSUMS of each release gem's file that
  # Bundler installs on the platform, as a Listed.
  def chosen = listed.group_by(&:name).filter_map { |_, files| best(files) }

  # Each line of the lock's CHECKSUMS for a release gem, as a Listed.
  private def listed
    checksums = File.read(File.join(@root, "Gemfile.lock"), newline: :universal)[/^CHECKSUMS\n(.*?)(?:\n\n|\z)/m, 1].to_s
    checksums.scan(CHECKSUM).map { |line| Listed.new(*line) }.select { |one| RELEASES.key?(one.name) }
  end

  # The file name, URL, and SHA-256 of each file of a release gem that
  # Bundler reads here: the one it installs, and the source gem. Bundler
  # checks every locked file that would install on this platform against
  # its source, and counts a source gem that vendor/cache lacks as yanked,
  # which a frozen bundle refuses.
  private def wanted
    (chosen | listed.select { |one| one.platform == Gem::Platform::RUBY }).map do |one|
      raise Failed, "Gemfile.lock has no SHA-256 for #{one.file}; write the one the release's SHA256SUMS lists" unless one.sha

      [one.file, format(RELEASES.fetch(one.name), version: one.release[/\A[^-]+/], file: one.file), one.sha]
    end
  end

  # The file Bundler installs: of those that install on this platform (as
  # Bundler's own check puts it), the one whose platform is closest to it.
  private def best(files)
    installable = files.select { |one| [Gem::Platform::RUBY, @platform].include?(one.platform) || one.platform === @platform }
    Gem::Platform.sort_best_platform_match(installable, @platform).first
  end

  private def place(file, url, sha)
    path = File.join(@root, CACHE, file)
    return if File.file?(path) && Digest::SHA256.file(path).hexdigest == sha

    @err.puts "tasks/release_gems.rb: fetching #{url}"
    bytes = @fetch.call(url)
    found = Digest::SHA256.hexdigest(bytes)
    raise Failed, "#{url} has the SHA-256 #{found}, and Gemfile.lock gives #{sha}; nothing was written" unless found == sha

    FileUtils.mkdir_p(File.dirname(path))
    partial = "#{path}.#{Process.pid}.partial"
    File.binwrite(partial, bytes)
    File.rename(partial, path)
  end
end

exit ReleaseGems.new(root: File.expand_path("..", __dir__)).call if $PROGRAM_NAME == __FILE__
