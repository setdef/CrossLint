# frozen_string_literal: true

require "test_helper"
require "open3"

module CrossLint
  # The page-features plugin, listed as a shared plugin from its folder of
  # this repository, on projects the tests write.
  class PageFeaturesTest < Minitest::Test
    URL = "https://github.com/setdef/CrossLint"

    def setup
      @root = Dir.mktmpdir("crosslint")
    end

    def teardown
      FileUtils.rm_rf(@root)
    end

    def test_asks_for_a_feature_file_at_the_matching_path_of_each_page_by_default
      %w[
        src/pages/home.tsx
        src/pages/admin/users.tsx
        src/pages/admin/roles.tsx
        features/home.feature
        features/admin/users.feature
        src/components/button.tsx
  ].each { write(@root, it, "") }
      result = check

      assert_equal [["src/pages/admin/roles.tsx", "page", "feature-exists", "no feature file at features/admin/roles.feature"]], findings(result)
      assert_equal "checked 3 page artifacts: 1 error", result.summary.line
    end

    def test_finds_pages_and_their_features_where_the_settings_say
      %w[
        web/src/screens/cart/CartScreen.tsx
        web/src/screens/cart/CartScreen.test.tsx
        web/src/screens/cart/useCart.ts
        web/src/screens/profile/ProfileScreen.tsx
        specs/screens/cart/CartScreen.feature
  ].each { write(@root, it, "") }
      result = check(%(page "./web/src/screens/{path}Screen.tsx"\n  feature "specs/screens/{path}Screen.feature"))

      assert_equal [["web/src/screens/profile/ProfileScreen.tsx", "page", "feature-exists", "no feature file at specs/screens/profile/ProfileScreen.feature"]],
        findings(result)
      assert_equal "checked 2 page artifacts: 1 error", result.summary.line
    end

    def test_takes_a_file_for_a_page_only_when_the_text_of_path_has_no_dot_in_its_last_segment
      %w[
        src/pages/Home.tsx
        src/pages/Home.test.tsx
        src/pages/Home.stories.tsx
        src/pages/Home.spec.tsx
        src/pages/v1.2/About.tsx
        src/pages/Other.page.tsx
        features/Home.feature
  ].each { write(@root, it, "") }
      result = check

      assert_equal [["src/pages/v1.2/About.tsx", "page", "feature-exists", "no feature file at features/v1.2/About.feature"]], findings(result)
      assert_equal "checked 6 page artifacts: 1 error", result.summary.line
    end

    def test_takes_a_file_for_a_page_when_a_suffix_is_in_the_page_pattern_and_not_in_what_path_matched
      %w[src/pages/Home.page.tsx src/pages/Home.test.page.tsx src/pages/v1.2/About.page.tsx src/pages/Home.tsx].each { write(@root, it, "") }
      result = check(%(page "src/pages/{path}.page.tsx"))

      assert_equal [
        ["src/pages/Home.page.tsx", "page", "feature-exists", "no feature file at features/Home.feature"],
        ["src/pages/v1.2/About.page.tsx", "page", "feature-exists", "no feature file at features/v1.2/About.feature"],
  ], findings(result)
      assert_equal "checked 3 page artifacts: 2 errors", result.summary.line
    end

    def test_takes_a_file_for_a_page_whatever_its_name_when_the_page_pattern_has_no_path
      %w[src/pages/Home.test.tsx].each { write(@root, it, "") }
      result = check(%(page "src/pages/{name}.tsx"\n  feature "features/all.feature"))

      assert_equal [["src/pages/Home.test.tsx", "page", "feature-exists", "no feature file at features/all.feature"]], findings(result)
    end

    def test_takes_a_feature_pattern_with_fewer_placeholders_than_the_page_pattern
      write(@root, "app/a/one/page.tsx", "")
      write(@root, "features/one.feature", "")

      assert_equal "checked 1 page artifact: no violations", check(%(page "app/{name}/{path}/page.tsx"\n  feature "features/{path}.feature")).summary.line
    end

    def test_warns_when_no_file_matches_the_page_pattern
      write(@root, "README.md", "")

      assert_equal [%(no file matches "src/pages/{path}.tsx", the primary pattern of role "page")], check.notices.map(&:message)
    end

    def test_refuses_a_setting_that_isnt_one_path_pattern_inside_the_project
      inside = "takes a path pattern inside the project, relative to its root, not"
      {
  %(page "a/{path}.tsx"\n  page "b/{path}.tsx") => "page is set twice; keep one",
  %(page "a" "b") => %(page takes one path pattern and nothing else, as in page "src/pages/{path}.tsx"),
  %(feature 1) => %(feature takes one path pattern and nothing else, as in feature "features/{path}.feature"),
  %(page "a" x=1) => %(page takes one path pattern and nothing else, as in page "src/pages/{path}.tsx"),
  %(page "a" { b; }) => %(page takes one path pattern and nothing else, as in page "src/pages/{path}.tsx"),
  %(page "") => %(page #{inside} ""),
  %(page "/src/{path}.tsx") => %(page #{inside} "/src/{path}.tsx"),
  %(page "C:/src/{path}.tsx") => %(page #{inside} "C:/src/{path}.tsx"),
  %(feature "../features/{path}.feature") => %(feature #{inside} "../features/{path}.feature"),
  %(page "src/{nam}.tsx") => %(page takes a path pattern, and CrossLint refused this one: declared artifact "page" with a path pattern "src/{nam}.tsx" has unknown placeholder "{nam}", did you mean "{name}"?),
  %(feature "features/{path}.{feature") =>
         %(feature takes a path pattern, and CrossLint refused this one: declared artifact "feature" with a path pattern "features/{path}.{feature" has a { that pairs with nothing),
  %(page "src/{name}.tsx") => %(feature has {path}, which page "src/{name}.tsx" doesn't, so a page gives it no value),
  %(page "src/{name}.tsx"\n  feature "f/{path}/{name}.feature") =>
         %(feature has {path}, which page "src/{name}.tsx" doesn't, so a page gives it no value),
  }.each do |settings, message|
        mistake = assert_raises(Mistake, settings) { check(settings) }

        assert_equal %(.config/crosslint/config.kdl: plugin "#{URL}" path="plugins/page-features": #{message}), mistake.text, settings
      end
    end

    private def check(settings = nil)
      block = settings ? " {\n  #{settings}\n}" : ""
      write(@root, ".config/crosslint/config.kdl", %(plugin "#{URL}" ref="v0.1.0" path="plugins/page-features"#{block}\n))
      Open3.capture3("git", "init", "-q", chdir: @root) unless File.directory?(File.join(@root, ".git"))
      repository = Adapters::MemorySharedPlugins::Repository.new(tags: { "v0.1.0" => ROOT }, branches: [], commits: {})
      shared_plugins = Adapters::MemorySharedPlugins.new({ URL => repository }, err: StringIO.new)
      App.new(crosslint_ruby: LoadedPlugins::CrossLintRuby.new, shared_plugins:).check(@root)
    end

    private def findings(result) = result.violations.map { [it.artifact, it.role, it.policy, it.message] }
  end
end
