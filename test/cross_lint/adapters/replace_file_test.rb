# frozen_string_literal: true

require "test_helper"

module CrossLint
  # What ReplaceFile can't show through the files that use it: what a signal
  # that comes partway through a write leaves, and the error a write ends
  # with when the system denies the rename and then the deletion of the file
  # it wrote beside.
  class ReplaceFileTest < Minitest::Test
    # Denies each File.rename in this thread while :crosslint_replace_rename_denied
    # is set, as Windows does over a file another program has open.
    module DeniedRenames
      def rename(from, to)
        raise Errno::EACCES, "rename" if Thread.current[:crosslint_replace_rename_denied]

        super
      end
    end
    File.singleton_class.prepend(DeniedRenames)

    # Denies each File.delete and File.unlink in this thread while
    # :crosslint_replace_delete_denied is set.
    module DeniedDeletes
      def delete(*files)
        raise Errno::EACCES, "delete" if Thread.current[:crosslint_replace_delete_denied]

        super
      end

      def unlink(*files)
        raise Errno::EACCES, "delete" if Thread.current[:crosslint_replace_delete_denied]

        super
      end
    end
    File.singleton_class.prepend(DeniedDeletes)

    # Writes half of what each File.binwrite in this thread is given, and
    # then raises :crosslint_replace_signal, while it is set, as Ctrl-C or
    # SIGTERM does when it comes partway through a write.
    module SignaledWrites
      def binwrite(path, contents, *)
        signal = Thread.current[:crosslint_replace_signal]
        return super unless signal

        super(path, contents[0, contents.size / 2])
        raise signal
      end
    end
    File.singleton_class.prepend(SignaledWrites)

    def setup
      @root = Dir.mktmpdir("crosslint")
      @file = File.join(@root, "a.txt")
    end

    def teardown
      FileUtils.rm_rf(@root)
    end

    def test_replaces_the_file_and_leaves_nothing_beside_it
      File.write(@file, "old")
      Adapters::ReplaceFile.call(@file, "new")

      assert_equal ["new", ["a.txt"]], [File.read(@file), Dir.children(@root)]
    end

    def test_leaves_the_file_as_it_was_and_nothing_beside_it_when_ctrl_c_or_sigterm_comes_partway_through_the_write
      [Interrupt.new, SignalException.new("TERM")].each do |signal|
        File.write(@file, "old")
        Thread.current[:crosslint_replace_signal] = signal

        assert_raises(SignalException) { Adapters::ReplaceFile.call(@file, "new, and longer") }
        assert_equal ["old", ["a.txt"]], [File.read(@file), Dir.children(@root)], signal.inspect
      ensure
        Thread.current[:crosslint_replace_signal] = nil
      end
    end

    def test_ends_with_the_error_of_the_rename_when_the_system_denies_the_deletion_of_the_file_it_wrote
      File.write(@file, "old")
      error = denying(:rename, :delete) { assert_raises(Errno::EACCES) { Adapters::ReplaceFile.call(@file, "new") } }

      assert_equal ["Permission denied - rename", "old"], [error.message, File.read(@file)]
    end

    private def denying(*actions)
      actions.each { |action| Thread.current[:"crosslint_replace_#{action}_denied"] = true }
      yield
    ensure
      actions.each { |action| Thread.current[:"crosslint_replace_#{action}_denied"] = nil }
    end
  end
end
