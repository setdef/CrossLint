# frozen_string_literal: true

# Puts the .gem files of the gems that only a GitHub release holds into
# vendor/cache, where Bundler finds them. ferro-kdl is one: its releases
# on GitHub carry a precompiled gem for each platform, and rubygems.org has
# none. Gemfile.lock's CHECKSUMS lists each platform's file with the
# SHA-256 the release's SHA256SUMS gives, and the script fetches each file
# that vendor/cache lacks, or holds with another SHA-256, and refuses one
# whose SHA-256 differs from the lock's. Bundler checks each file against
# the lock again as it installs it.
#
#   ruby tasks/release_gems.rb
#
# tasks/setup.rb and .github/scripts/build-archive.sh run it before
# bundle install. It says on standard error which URL it is about to
# fetch, with no query or fragment (a redirect's holds signed tokens), and
# gives each request a time limit.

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

    def initialize(err: $stderr, total: TOTAL)
      @err = err
      @total = total
    end

    def call(url) = Timeout.timeout(@total, Failed, "#{shown(url)} wasn't all there after #{@total} seconds") { get(url, REDIRECTS) }

    private def get(url, redirects)
      uri = URI(url)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: OPEN, read_timeout: READ) do |http|
        http.get(uri.request_uri)
      end
      case response
      when Net::HTTPSuccess then response.body
      when Net::HTTPRedirection then redirect(url, response.fetch("location"), redirects)
      else raise Failed, "#{shown(url)} answered #{response.code} #{response.message}"
      end
    rescue SystemCallError, IOError, SocketError, Net::OpenTimeout, Net::ReadTimeout, OpenSSL::SSL::SSLError => error
      raise Failed, "couldn't fetch #{shown(url)}: #{error.message}"
    end

    private def redirect(url, location, redirects)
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
    # tokens, so the host and path stay and the query and fragment go.
    private def shown(url)
      uri = URI(url)
      uri.query = nil
      uri.fragment = nil
      uri.to_s
    end
  end

  def initialize(root:, err: $stderr, fetch: Download.new(err:))
    @root = root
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

  # The file name, URL, and SHA-256 of each release gem the lock lists.
  private def wanted
    checksums = File.read(File.join(@root, "Gemfile.lock"))[/^CHECKSUMS\n(.*?)(?:\n\n|\z)/m, 1].to_s
    checksums.scan(CHECKSUM).filter_map do |name, release, sha|
      url = RELEASES[name] or next
      file = "#{name}-#{release}.gem"
      raise Failed, "Gemfile.lock has no SHA-256 for #{file}; write the one the release's SHA256SUMS lists" unless sha

      [file, format(url, version: release[/\A[^-]+/], file:), sha]
    end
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
