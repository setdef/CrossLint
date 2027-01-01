# frozen_string_literal: true

require "test_helper"

module CrossLint
  class SharedPluginTest < Minitest::Test
    SharedPlugin = Core::SharedPlugin

    def test_names_a_plugin_for_the_last_part_of_its_repositorys_url
      urls = [
        "https://github.com/OWNER/signatures",
        "https://github.com/OWNER/signatures.git",
        "https://github.com/OWNER/signatures/",
        "https://github.com/OWNER/signatures.git//",
        "file:///tmp/a.b_c-d",
  ]

      assert_equal %w[signatures signatures signatures signatures a.b_c-d], urls.map { |url| SharedPlugin.plugin_name(url) }
    end

    def test_names_no_plugin_for_a_last_part_that_isnt_letters_digits_and_dot_underscore_dash
      urls = [
        "https://example.com/OWNER/a b",
        "https://example.com/OWNER/café",
        "https://example.com/OWNER/a:b",
        "https://example.com/OWNER/..",
        "https://example.com/OWNER/.",
        "https://example.com/OWNER/.git",
        "https://example.com/OWNER/a\nb",
        "",
  ]

      assert_equal [nil] * urls.size, urls.map { |url| SharedPlugin.plugin_name(url) }
    end

    def test_takes_a_tag_name_or_a_full_sha_as_a_ref
      refs = ["v1.2.0", "1.2.0", "release/2026.1", "v1.0.0+build.5", "2.0.0-rc.1", "a" * 40, "A1" * 20, "a" * 39, "#{'a' * 41}g"]

      assert_equal [true] * refs.size, refs.map { |ref| SharedPlugin.ref?(ref) }
    end

    def test_takes_no_ref_with_a_character_git_reads_as_part_of_a_refspec
      refs = ["", "-v1", ".v1", "a:b", "a*", "a?", "a[", "a^", "a~", "a b", "a\\b", "a\nb", "v1\n", "café"]

      assert_equal [false] * refs.size, refs.map { |ref| SharedPlugin.ref?(ref) }
    end

    def test_knows_a_full_sha_from_a_tag_that_looks_like_one
      assert_equal [true, true, false, false, false], ["a" * 40, "0123456789ABCDEFabcdef0123456789ABCDEFab", "a" * 39, "a" * 41, "#{'a' * 39}g"]
        .map { |ref| SharedPlugin.sha?(ref) }
      assert_equal [false], ["#{'a' * 40}\n"].map { |ref| SharedPlugin.sha?(ref) }
    end

    def test_takes_a_relative_path_of_folders_joined_by_a_slash
      paths = ["plugins/markdown-links", "a", "a.b/c_d/e-f", "..a/b", "a/b..", "a/.hidden"]

      assert_equal [nil] * paths.size, paths.map { |path| SharedPlugin.path_problem(path) }
    end

    def test_says_what_is_wrong_with_a_path
      problems = {
        "" => "is empty",
        "a\\b" => "has a backslash; write the folders with / between them",
        "/a" => "is absolute; write it relative to the repository's root",
        "C:/a" => "is absolute; write it relative to the repository's root",
        "c:a" => "is absolute; write it relative to the repository's root",
        "a//b" => "has an empty part; write each folder's name, with a single / between them",
        "a/" => "has an empty part; write each folder's name, with a single / between them",
        "a/b/" => "has an empty part; write each folder's name, with a single / between them",
        "a/c:y" => "ends in a folder whose name has other characters than letters, digits, and . _ -; a plugin's name is its folder's name",
        "a/b/." => "has \".\"; write each folder's name, with a single / between them",
        "a/b/.." => "has \"..\"; write each folder's name, with a single / between them",
        "." => "has \".\"; write each folder's name, with a single / between them",
        "a/./b" => "has \".\"; write each folder's name, with a single / between them",
        "../a" => "has \"..\"; write each folder's name, with a single / between them",
        "a/../b" => "has \"..\"; write each folder's name, with a single / between them",
        "a/b c" => "ends in a folder whose name has other characters than letters, digits, and . _ -; a plugin's name is its folder's name",
        "a\nb" => "ends in a folder whose name has other characters than letters, digits, and . _ -; a plugin's name is its folder's name",
      }

      assert_equal problems.values, problems.keys.map { |path| SharedPlugin.path_problem(path) }
    end

    def test_refuses_a_path_naming_the_problem_and_the_path_but_not_a_missing_one_or_a_good_one
      assert_equal %(has a path= that has ".."; write each folder's name, with a single / between them: "../x"), SharedPlugin.path_refusal("../x")
      assert_equal [nil, nil], [SharedPlugin.path_refusal(nil), SharedPlugin.path_refusal("plugins/a")]
    end

    def test_a_listed_plugin_is_named_for_its_path_or_else_its_repository_and_has_no_path_unless_given_one
      listing = -> (path) { Core::ListedPlugin.new(name: "https://example.com/o/repo.git", ref: "v1", path:, settings: [], place: Core::Place.new(file: "c.kdl", nodes: [%(plugin "https://example.com/o/repo.git")])) }
      bare = Core::ListedPlugin.new(name: "https://example.com/o/repo.git", ref: "v1", settings: [], place: Core::Place.new(file: "c.kdl", nodes: [%(plugin "https://example.com/o/repo.git")]))

      assert_equal %w[markdown-links x repo], [listing.call("plugins/markdown-links").plugin_name, listing.call("x").plugin_name, bare.plugin_name]
      assert_equal [nil, "https://example.com/o/repo.git"], [bare.path, bare.shown]
      assert_equal "https://example.com/o/repo.git (plugins/x)", listing.call("plugins/x").shown
    end

    def test_says_what_is_wrong_with_a_ref
      assert_equal "ext::x doesn't start with https:// or file://", Core::FetchError.scheme("ext::x", ["https://", "file://"]).message
      errors = [
        Core::FetchError.bad_ref("a:b"),
        Core::FetchError.branch("main"),
        Core::FetchError.no_tag("v9"),
        Core::FetchError.no_commit("abc"),
  ]

      assert_equal [
        '"a:b" is neither a tag name nor a full 40-character commit SHA',
        "main is a branch, and a ref is a tag or a full 40-character commit SHA",
        "the repository has no tag v9, and a ref is a tag or a full 40-character commit SHA",
        "the repository has no commit abc",
  ], errors.map(&:message)
      assert(errors.all? { |error| error.is_a?(StandardError) })
    end
  end
end
