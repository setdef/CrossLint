# frozen_string_literal: true

require "test_helper"
require "json"
require "rubygems/package"
require "socket"
require "stringio"
require "zlib"
require_relative "../../tasks/npm_packages"

# The choice of the packages that npm gets, with a server on this computer in
# npm's place, which answers 200 with the body +@npm+ has for a path, and 404
# for any other path.
class NpmPackagesTest < Minitest::Test
  NAMES = %w[crosslint-darwin-arm64 crosslint-linux-x64 crosslint-win32-x64].freeze

  def setup
    @root = Dir.mktmpdir("npm-packages")
    @built = File.join(@root, "built")
    @chosen = File.join(@root, "chosen")
    FileUtils.mkdir(@built)
    NAMES.each { |name| File.binwrite(File.join(@built, "#{name}-1.2.3.tgz"), name) }
    pack("package.json" => JSON.generate(name: "crosslint", version: "1.2.3", optionalDependencies: NAMES.to_h { [it, "1.2.3"] }), "bin/crosslint.js" => "start")
    @npm = NAMES.to_h { ["/#{it}", "{}"] }
    @asked = []
    @said = StringIO.new
    @server = TCPServer.new("127.0.0.1", 0)
    @thread = Thread.new { loop { answer(@server.accept) } }
  end

  def teardown
    @thread.kill.join
    @server.close
    FileUtils.remove_entry(@root)
  end

  def test_leaves_every_package_as_it_was_built_when_npm_has_each_platforms
    choose

    assert_equal bytes(@built), bytes(@chosen)
    assert_equal ["/crosslint/1.2.3", *NAMES.map { "/#{it}" }], @asked
  end

  def test_leaves_out_a_platform_that_npm_lacks_and_has_the_main_package_list_the_others
    @npm.delete("/crosslint-win32-x64")

    choose

    assert_equal %w[crosslint-1.2.3.tgz crosslint-darwin-arm64-1.2.3.tgz crosslint-linux-x64-1.2.3.tgz], bytes(@chosen).keys
    files = unpack
    assert_equal({ "name" => "crosslint", "version" => "1.2.3", "optionalDependencies" => { "crosslint-darwin-arm64" => "1.2.3", "crosslint-linux-x64" => "1.2.3" } }, JSON.parse(files.fetch("package/package.json").first))
    assert_equal ["start", 0o755], files.fetch("package/bin/crosslint.js")
    assert_includes @said.string, "npm lacks crosslint-win32-x64, so this release leaves it out"
  end

  # npm takes a version only once, and Cutter stops at other bytes under it.
  def test_writes_the_same_main_package_again_once_npm_has_it_whatever_npm_got_since
    @npm.delete("/crosslint-win32-x64")
    choose
    first = bytes(@chosen)
    @npm["/crosslint-win32-x64"] = "{}"
    @npm["/crosslint/1.2.3"] = unpack.fetch("package/package.json").first

    FileUtils.rm_r(@chosen)
    choose

    assert_equal first, bytes(@chosen)
  end

  def test_takes_in_a_platform_that_npm_got_before_the_main_package
    @npm.delete("/crosslint-win32-x64")
    choose
    @npm["/crosslint-win32-x64"] = "{}"

    FileUtils.rm_r(@chosen)
    choose

    assert_equal bytes(@built), bytes(@chosen)
  end

  def test_writes_nothing_when_npm_gives_no_answer_it_knows
    @npm["/crosslint-linux-x64"] = nil

    assert_match(%r{\Anpm answered 503 to http://127\.0\.0\.1:\d+/crosslint-linux-x64\z}, refusal)
    refute_path_exists @chosen
  end

  def test_writes_nothing_when_npm_cant_be_reached
    url = "http://127.0.0.1:#{TCPServer.open('127.0.0.1', 0) { it.addr[1] }}"

    assert_match(%r{\Acan't ask npm for #{url}/crosslint/1\.2\.3: }, refusal(url))
    refute_path_exists @chosen
  end

  def test_fails_when_npm_lacks_every_platform
    @npm.clear

    assert_equal "npm has none of crosslint-darwin-arm64, crosslint-linux-x64, crosslint-win32-x64", refusal
  end

  private def choose(url = "http://127.0.0.1:#{@server.addr[1]}") = NpmPackages.new(registry: url, log: @said).choose(@built, @chosen)

  private def refusal(...) = assert_raises(NpmPackages::Failure) { choose(...) }.message

  private def answer(client)
    path = client.gets.split[1]
    nil until client.gets.strip.empty?
    @asked << path
    status = @npm.key?(path) ? @npm[path] && "200 OK" : "404 Not Found"
    respond(client, status || "503 Service Unavailable", @npm[path].to_s)
  end

  private def respond(client, status, body)
    client.write("HTTP/1.1 #{status}\r\nContent-Length: #{body.bytesize}\r\nConnection: close\r\n\r\n#{body}")
    client.close
  end

  private def bytes(folder) = Dir.children(folder).sort.to_h { [it, File.binread(File.join(folder, it))] }

  private def pack(files)
    Zlib::GzipWriter.open(File.join(@built, "crosslint-1.2.3.tgz")) do |gzip|
      Gem::Package::TarWriter.new(gzip) do |tar|
        files.each { |path, text| tar.add_file_simple("package/#{path}", path.start_with?("bin/") ? 0o755 : 0o644, text.bytesize) { |file| file.write(text) } }
      end
    end
  end

  private def unpack
    Zlib::GzipReader.open(File.join(@chosen, "crosslint-1.2.3.tgz")) do |gzip|
      Gem::Package::TarReader.new(gzip).to_h { |entry| [entry.full_name, [entry.read, entry.header.mode]] }
    end
  end
end
