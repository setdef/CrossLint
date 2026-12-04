# frozen_string_literal: true

module CrossLint
  module Testing
    module ProjectFilesContract
      def test_lists_every_file_git_sees_and_none_it_ignores
        listed = ["README.md", "lib/app.rb", "lib/app/deep/one.rb", ".hidden"]
        port = project_files_port(listed:, ignored: ["coverage/index.html", "lib/app.rb.orig"])

        assert_equal listed.sort, port.files(project_root).sort
      end

      def test_says_whether_a_path_exists_by_its_exact_name
        port = project_files_port(listed: ["lib/app/one.rb"], ignored: ["tmp/cache.bin"])
        found = ["lib/app/one.rb", "lib/app", "tmp/cache.bin", "lib/app/One.rb", "Lib/app/one.rb", "lib/app/two.rb", "lib/app/one"]

        assert_equal [true, true, true, false, false, false, false], found.map { |path| port.exist?(project_root, path) }
      end

      def test_reads_a_file_by_its_exact_name
        port = project_files_port(listed: ["lib/app.rb"], ignored: ["tmp/cache.txt"])
        text = port.read(project_root, "lib/app.rb")

        assert_equal ["lib/app.rb\n", Encoding::UTF_8, "tmp/cache.txt\n"], [text, text.encoding, port.read(project_root, "tmp/cache.txt")]
        missing = ["lib/App.rb", "lib/other.rb"].map { |path| assert_raises(Errno::ENOENT) { port.read(project_root, path) }.message }

        assert_equal ["No such file or directory - lib/App.rb", "No such file or directory - lib/other.rb"], missing
      end

      def test_cannot_read_a_file_that_links_to_a_path_outside_the_project
        port = project_files_port(listed: ["lib/app.rb", "link.txt"], linked_out: ["link.txt"])
        refused = assert_raises(Errno::ENOENT) { port.read(project_root, "link.txt") }

        assert_equal "No such file or directory - link.txt", refused.message
        assert_equal "lib/app.rb\n", port.read(project_root, "lib/app.rb")
      end

      def test_stops_at_a_root_outside_a_git_working_tree
        root = outside_root
        mistake = assert_raises(Core::Mistake) { project_files_port(listed: []).files(root) }

        assert_equal "#{root} isn't in a Git working tree, and CrossLint lists a project's files with Git; " \
          "run git init in the project's root", mistake.message
      end
    end
  end
end
