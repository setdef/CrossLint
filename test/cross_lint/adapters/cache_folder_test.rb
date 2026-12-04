# frozen_string_literal: true

require "test_helper"

class CacheFolderTest < Minitest::Test
  cover "CrossLint::Adapters::CacheFolder*"

  def test_keeps_its_cache_in_xdg_cache_home_or_dot_cache_in_the_home_folder
    xdg = File.expand_path("/xdg/cache")
    home = -> { File.expand_path("/home/me") }
    cache = -> (env, where = home) { CrossLint::Adapters::CacheFolder.for(env, windows: false, home: where).path }
    dot_cache = File.join(home.call, ".cache", "crosslint")

    assert_equal [File.join(xdg, "crosslint"), dot_cache, dot_cache, dot_cache],
      [
        cache.call({ "XDG_CACHE_HOME" => xdg }, -> { raise "no home needed" }),
        cache.call({}),
        cache.call({ "XDG_CACHE_HOME" => "" }),
        cache.call({ "XDG_CACHE_HOME" => "relative/cache" }),
]
  end

  def test_keeps_its_cache_in_local_app_data_on_windows
    local = File.expand_path("/local")
    home = -> { File.expand_path("/home/me") }
    cache = -> (env, where = home) { CrossLint::Adapters::CacheFolder.for(env, windows: true, home: where).path }
    fallback = File.join(home.call, "AppData", "Local", "crosslint", "cache")

    assert_equal [File.join(local, "crosslint", "cache"), fallback, fallback],
      [cache.call({ "LOCALAPPDATA" => local }, -> { raise "no home needed" }), cache.call({}), cache.call({ "LOCALAPPDATA" => "" })]
  end
end
