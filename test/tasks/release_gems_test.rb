# frozen_string_literal: true

require "test_helper"
require "socket"
require_relative "../../tasks/release_gems"

# tasks/release_gems.rb in a folder of these tests' own, with a fetch that
# answers from a table, and its download against a server on this
# computer.
class ReleaseGemsTest < Minitest::Test
  MAC = "ferro-kdl-0.2.0-arm64-darwin.gem"
  LINUX = "ferro-kdl-0.2.0-x86_64-linux-gnu.gem"
  WINDOWS = "ferro-kdl-0.2.0-x64-mingw-ucrt.gem"
  RELEASE = "https://github.com/setdef/Ferro/releases/download/ferro-kdl/v0.2.0/"

  # Answers each URL from a table, and records which it was asked for.
  class FakeFetch
    attr_reader :asked

    def initialize(answers)
      @answers = answers
      @asked = []
    end

    def call(url)
      @asked << url
      @answers.fetch(url)
    end
  end

  # Answers every request with one response, and records the hosts it was
  # asked to start a request to, as Net::HTTP.start is asked.
  class FakeHTTP
    attr_reader :hosts

    def initialize(answer)
      @answer = answer
      @hosts = []
    end

    def start(host, *, **)
      @hosts << host
      @answer
    end
  end

  def setup
    @root = Dir.mktmpdir("release-gems")
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_fetches_the_file_of_a_release_gem_the_lock_lists_for_this_platform_into_vendor_cache_and_says_so
    lock({ MAC => "mac", LINUX => "linux", WINDOWS => "windows" })
    fetch = FakeFetch.new({ "#{RELEASE}#{MAC}" => "mac" })

    status, err = release_gems(fetch)

    assert_equal 0, status
    assert_equal ["mac"], Dir.children(File.join(@root, "vendor/cache")).map { |file| File.binread(File.join(@root, "vendor/cache", file)) }
    assert_equal ["tasks/release_gems.rb: fetching #{RELEASE}#{MAC}"], err.lines(chomp: true)
    assert_empty Dir.glob("vendor/cache/*.partial", base: @root)
  end

  def test_fetches_ferro_usage_lib_from_its_own_release
    file = "ferro-usage_lib-0.12.0-arm64-darwin.gem"
    write("Gemfile.lock", "CHECKSUMS\n  ferro-usage_lib (0.12.0-arm64-darwin) sha256=#{sha('usage')}\n")
    url = "https://github.com/setdef/Ferro/releases/download/ferro-usage_lib/v0.12.0/#{file}"
    fetch = FakeFetch.new({ url => "usage" })

    status, = release_gems(fetch)

    assert_equal 0, status
    assert_equal [url], fetch.asked
  end

  def test_chooses_the_file_for_each_platform_the_way_bundler_does
    {
      "x86_64-linux" => LINUX,
      "x64-mingw-ucrt" => WINDOWS,
      "arm64-darwin-25" => MAC,
    }.each do |local, file|
      lock({ MAC => "mac", LINUX => "linux", WINDOWS => "windows" })
      fetch = FakeFetch.new({ "#{RELEASE}#{file}" => file })

      release_gems(fetch, platform: Gem::Platform.new(local))

      assert_equal ["#{RELEASE}#{file}"], fetch.asked, local
    end
  end

  def test_chooses_the_most_specific_file_of_those_that_install_on_this_platform
    lock({ "ferro-kdl-0.2.0.gem" => "ruby", LINUX => "linux" })
    cache("ferro-kdl-0.2.0.gem", "ruby")
    fetch = FakeFetch.new({ "#{RELEASE}#{LINUX}" => "linux" })

    release_gems(fetch, platform: Gem::Platform.new("x86_64-linux"))

    assert_equal ["#{RELEASE}#{LINUX}"], fetch.asked
  end

  def test_chooses_the_file_for_any_platform_when_no_other_installs_here
    lock({ "ferro-kdl-0.2.0.gem" => "ruby", LINUX => "linux" })
    fetch = FakeFetch.new({ "#{RELEASE}ferro-kdl-0.2.0.gem" => "ruby" })

    release_gems(fetch, platform: Gem::Platform.new("arm64-darwin-25"))

    assert_equal ["#{RELEASE}ferro-kdl-0.2.0.gem"], fetch.asked
  end

  def test_fetches_the_source_gem_beside_the_file_bundler_installs_since_bundler_checks_the_lock_against_both
    lock({ "ferro-kdl-0.2.0.gem" => "ruby", LINUX => "linux", MAC => "mac" })
    fetch = FakeFetch.new({ "#{RELEASE}#{LINUX}" => "linux", "#{RELEASE}ferro-kdl-0.2.0.gem" => "ruby" })

    status, = release_gems(fetch, platform: Gem::Platform.new("x86_64-linux"))

    assert_equal 0, status
    assert_equal ["#{RELEASE}#{LINUX}", "#{RELEASE}ferro-kdl-0.2.0.gem"], fetch.asked
  end

  def test_fetches_nothing_when_no_file_the_lock_lists_installs_on_this_platform
    lock({ MAC => "mac", LINUX => "linux" })
    fetch = FakeFetch.new({})

    status, err = release_gems(fetch, platform: Gem::Platform.new("x64-mingw-ucrt"))

    assert_equal [0, "", []], [status, err, fetch.asked]
  end

  def test_fetches_nothing_for_a_file_vendor_cache_holds_with_the_locks_sha_256
    lock({ MAC => "mac" })
    cache(MAC, "mac")
    fetch = FakeFetch.new({})

    status, err = release_gems(fetch)

    assert_equal [0, "", []], [status, err, fetch.asked]
  end

  def test_fetches_a_file_again_when_the_one_in_vendor_cache_has_another_sha_256
    lock({ MAC => "mac" })
    cache(MAC, "old")

    status, = release_gems(FakeFetch.new({ "#{RELEASE}#{MAC}" => "mac" }))

    assert_equal [0, "mac"], [status, File.binread(File.join(@root, "vendor/cache", MAC))]
  end

  def test_refuses_a_file_whose_sha_256_differs_from_the_locks_and_writes_nothing
    lock({ MAC => "mac" })

    status, err = release_gems(FakeFetch.new({ "#{RELEASE}#{MAC}" => "tampered" }))

    assert_equal 1, status
    assert_equal "tasks/release_gems.rb: #{RELEASE}#{MAC} has the SHA-256 #{sha('tampered')}, and Gemfile.lock gives #{sha('mac')}; nothing was written",
      err.lines(chomp: true).last
    refute_path_exists File.join(@root, "vendor/cache", MAC)
  end

  def test_refuses_a_release_gem_the_lock_gives_no_sha_256
    write("Gemfile.lock", "GEM\n  specs:\n\nCHECKSUMS\n  ferro-kdl (0.2.0-arm64-darwin)\n\nBUNDLED WITH\n  4.1.0\n")
    fetch = FakeFetch.new({})

    status, err = release_gems(fetch)

    assert_equal [1, []], [status, fetch.asked]
    assert_equal "tasks/release_gems.rb: Gemfile.lock has no SHA-256 for #{MAC}; write the one the release's SHA256SUMS lists\n", err
  end

  def test_leaves_the_gems_rubygems_org_has_and_the_lines_outside_checksums_to_bundler
    write("Gemfile.lock", "GEM\n  specs:\n    ferro-kdl (0.2.0-arm64-darwin)\n\nCHECKSUMS\n  cross_lint (0.4.4)\n  rake (13.4.2) sha256=#{sha('rake')}\n\nBUNDLED WITH\n  4.1.0\n")
    fetch = FakeFetch.new({})

    status, err = release_gems(fetch)

    assert_equal [0, "", []], [status, err, fetch.asked]
  end

  def test_the_download_follows_a_redirect_and_gives_the_body
    serve(["HTTP/1.1 302 Found\r\nLocation: /file\r\nContent-Length: 0\r\n\r\n", "HTTP/1.1 200 OK\r\nContent-Length: 4\r\n\r\ngems"]) do |url|
      assert_equal "gems", ReleaseGems::Download.new(err: StringIO.new).call(url)
    end
  end

  def test_the_download_says_on_standard_error_which_url_it_is_about_to_follow_a_redirect_to
    err = StringIO.new
    serve(["HTTP/1.1 302 Found\r\nLocation: /storage\r\nContent-Length: 0\r\n\r\n", "HTTP/1.1 200 OK\r\nContent-Length: 4\r\n\r\ngems"]) do |url|
      ReleaseGems::Download.new(err:).call(url)

      assert_equal ["tasks/release_gems.rb: fetching #{url.sub('/file', '/storage')}"], err.string.lines(chomp: true)
    end
  end

  def test_the_download_leaves_the_query_and_fragment_of_a_redirect_off_standard_error
    err = StringIO.new
    location = "/storage?sig=SECRETSIG&jwt=SECRETJWT#part"
    serve(["HTTP/1.1 302 Found\r\nLocation: #{location}\r\nContent-Length: 0\r\n\r\n", "HTTP/1.1 200 OK\r\nContent-Length: 4\r\n\r\ngems"]) do |url|
      ReleaseGems::Download.new(err:).call(url)

      assert_equal ["tasks/release_gems.rb: fetching #{url.sub('/file', '/storage')}"], err.string.lines(chomp: true)
    end
  end

  def test_the_download_leaves_the_query_of_a_redirect_off_the_message_of_a_failure_after_it
    serve(["HTTP/1.1 302 Found\r\nLocation: /storage?sig=SECRETSIG\r\nContent-Length: 0\r\n\r\n", "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\n\r\n"]) do |url|
      failed = assert_raises(ReleaseGems::Failed) { ReleaseGems::Download.new(err: StringIO.new).call(url) }

      assert_equal "#{url.sub('/file', '/storage')} answered 404 Not Found", failed.message
    end
  end

  def test_the_download_leaves_the_query_of_a_redirect_off_the_message_of_a_refused_downgrade
    http = FakeHTTP.new(redirect("http://example.com/plain?sig=SECRETSIG"))

    failed = assert_raises(ReleaseGems::Failed) { ReleaseGems::Download.new(err: StringIO.new, http:).call("https://example.com/file?jwt=SECRETJWT") }

    assert_equal "https://example.com/file redirects to http://example.com/plain, which isn't https", failed.message
  end

  def test_the_download_leaves_the_user_name_and_password_of_a_redirect_off_standard_error_and_off_a_failure_after_it
    err = StringIO.new
    http = FakeHTTP.new(redirect("https://someone:SECRETPASS@example.com/storage"))

    failed = assert_raises(ReleaseGems::Failed) { ReleaseGems::Download.new(err:, http:).call("https://example.com/file") }

    assert_equal ["tasks/release_gems.rb: fetching https://example.com/storage"] * 5, err.string.lines(chomp: true)
    assert_equal "https://example.com/storage redirects more than 5 times", failed.message
  end

  def test_the_download_stops_at_a_redirect_that_says_no_where_to
    http = FakeHTTP.new(Net::HTTPFound.new("1.1", "302", "Found"))

    failed = assert_raises(ReleaseGems::Failed) { ReleaseGems::Download.new(err: StringIO.new, http:).call("https://example.com/file") }

    assert_equal "https://example.com/file redirects without saying where to", failed.message
  end

  def test_the_download_refuses_a_redirect_from_https_to_plain_http_and_names_both_urls
    http = FakeHTTP.new(redirect("http://example.com/plain"))
    err = StringIO.new

    failed = assert_raises(ReleaseGems::Failed) { ReleaseGems::Download.new(err:, http:).call("https://example.com/file") }

    assert_equal "https://example.com/file redirects to http://example.com/plain, which isn't https", failed.message
    assert_equal ["example.com"], http.hosts
    assert_empty err.string
  end

  def test_the_download_stops_at_its_time_limit_for_a_server_that_keeps_sending_a_little_at_a_time
    server = TCPServer.new("127.0.0.1", 0)
    thread = Thread.new do
      client = server.accept
      client.gets("\r\n\r\n")
      client.write("HTTP/1.1 200 OK\r\nContent-Length: 1000\r\n\r\n")
      loop do
        client.write("x")
        sleep 0.05
      end
    rescue SystemCallError, IOError
      nil
    end
    url = "http://127.0.0.1:#{server.addr[1]}/file"

    failed = assert_raises(ReleaseGems::Failed) { ReleaseGems::Download.new(err: StringIO.new, total: 0.5).call(url) }

    assert_equal "#{url} wasn't all there after 0.5 seconds", failed.message
  ensure
    thread&.kill
    server&.close
  end

  def test_the_download_stops_at_an_answer_that_is_neither_the_file_nor_a_redirect
    serve(["HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\n\r\n"]) do |url|
      failed = assert_raises(ReleaseGems::Failed) { ReleaseGems::Download.new(err: StringIO.new).call(url) }

      assert_equal "#{url} answered 404 Not Found", failed.message
    end
  end

  def test_the_download_stops_after_five_redirects
    serve(["HTTP/1.1 302 Found\r\nLocation: /again\r\nContent-Length: 0\r\n\r\n"] * 6) do |url|
      failed = assert_raises(ReleaseGems::Failed) { ReleaseGems::Download.new(err: StringIO.new).call(url) }

      assert_match(/redirects more than 5 times\z/, failed.message)
    end
  end

  def test_the_download_stops_where_nothing_answers
    server = TCPServer.new("127.0.0.1", 0)
    url = "http://127.0.0.1:#{server.addr[1]}/file"
    server.close

    failed = assert_raises(ReleaseGems::Failed) { ReleaseGems::Download.new(err: StringIO.new).call(url) }

    assert_match(/\Acouldn't fetch #{Regexp.escape(url)}: /, failed.message)
  end

  private def release_gems(fetch, platform: Gem::Platform.new("arm64-darwin-25"))
    err = StringIO.new
    status = ReleaseGems.new(root: @root, platform:, fetch:, err:).call
    [status, err.string]
  end

  # A Gemfile.lock whose CHECKSUMS gives each file's SHA-256, of its text.
  private def lock(files)
    lines = files.map { |file, text| "  ferro-kdl (#{file.delete_prefix('ferro-kdl-').delete_suffix('.gem')}) sha256=#{sha(text)}\n" }
    write("Gemfile.lock", "GEM\n  remote: https://rubygems.org/\n  specs:\n\nCHECKSUMS\n#{lines.join}\nBUNDLED WITH\n  4.1.0\n")
  end

  private def redirect(location)
    Net::HTTPFound.new("1.1", "302", "Found").tap { |answer| answer["location"] = location }
  end

  private def cache(file, text) = write(File.join("vendor/cache", file), text)

  private def write(name, text)
    path = File.join(@root, name)
    FileUtils.mkdir_p(File.dirname(path))
    File.binwrite(path, text)
  end

  private def sha(text) = Digest::SHA256.hexdigest(text)

  # Answers one connection with each of `answers` in turn, on this
  # computer, and yields the URL to ask.
  private def serve(answers)
    server = TCPServer.new("127.0.0.1", 0)
    thread = Thread.new do
      answers.each do |answer|
        client = server.accept
        client.gets("\r\n\r\n")
        client.write(answer)
        client.close
      end
    end
    yield "http://127.0.0.1:#{server.addr[1]}/file"
  ensure
    thread&.join(5)
    server&.close
  end
end
