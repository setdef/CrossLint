# frozen_string_literal: true

require "test_helper"

module CrossLint
  class MemoryProjectFilesTest < Minitest::Test
    include Testing::ProjectFilesContract

    def project_files_port(listed:, ignored: [], linked_out: [])
      contents = (listed + ignored - linked_out).to_h { |path| [path, "#{path}\n"] }
      Adapters::MemoryProjectFiles.new({ project_root => listed }, ignored: { project_root => ignored }, contents: { project_root => contents })
    end

    def project_root = "/memory/app"

    def outside_root = "/memory/elsewhere"

    def test_holds_no_project_unless_it_is_given_some
      port = Adapters::MemoryProjectFiles.new

      assert_raises(Core::Mistake) { port.files(project_root) }
      refute port.exist?(project_root, "lib")
      assert_raises(Errno::ENOENT) { port.read(project_root, "lib/a.rb") }
    end

    def test_finds_a_listed_file_with_no_ignored_files_given
      assert Adapters::MemoryProjectFiles.new({ project_root => ["a.rb"] }).exist?(project_root, "a.rb")
    end
  end
end
