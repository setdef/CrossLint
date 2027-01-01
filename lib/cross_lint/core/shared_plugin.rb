# frozen_string_literal: true

module CrossLint
  module Core
    module SharedPlugin
      # A name of "." or ".." would leave the cache's folder.
      NAME = /\A(?!\.{1,2}\z)[\w.-]+\z/

      SHA = /\A\h{40}\z/

      # Git reads ":" and "*" in a ref as part of a refspec, so only the
      # characters a tag name usually has pass.
      TAG = %r{\A[A-Za-z0-9][A-Za-z0-9._/+-]*\z}

      def self.plugin_name(url)
        # split drops the empty parts a trailing slash leaves.
        last = url.split("/").last.to_s.delete_suffix(".git")
        last if last.match?(NAME)
      end

      def self.ref?(ref) = ref.match?(TAG)

      def self.path_problem(path)
        if path.empty?
          "is empty"
        elsif path.include?("\\")
          "has a backslash; write the folders with / between them"
        elsif path.start_with?("/") || path.match?(/\A[A-Za-z]:/)
          "is absolute; write it relative to the repository's root"
        elsif path.end_with?("/") || path.include?("//")
          "has an empty part; write each folder's name, with a single / between them"
        elsif (dots = path.split("/").find { |part| part == "." || part == ".." })
          "has #{dots.dump}; write each folder's name, with a single / between them"
        # The last folder is cut at the last /, not by File.basename, which
        # on Windows drops a drive letter such as "c:".
        elsif !path.split("/").last.match?(NAME)
          "ends in a folder whose name has other characters than letters, digits, and . _ -; a plugin's name is its folder's name"
        end
      end

      def self.path_refusal(path)
        return unless path

        problem = path_problem(path)
        "has a path= that #{problem}: #{path.dump}" if problem
      end

      def self.sha?(ref) = ref.match?(SHA)

      def self.credentials?(url)
        # Everything between the scheme and the first /, ?, or # is the
        # authority, and a user name or password comes before an @ in it.
        url.match?(%r{\A\s*[a-z][a-z0-9+.-]*://[^/?#]*@}i)
      end

      def self.query_or_fragment?(url) = url.match?(%r{\A\s*[a-z][a-z0-9+.-]*://[^?#]*[?#]}i)

      def self.secret?(text) = credentials?(text) || query_or_fragment?(text)

      def self.refuse_secrets(configuration)
        # Every listing is checked, since a name that is no plugin, such as
        # one with the scheme http, is printed in the mistake that says so.
        configuration.plugins.each do |listing|
          raise Mistake.credentials(listing.place) if credentials?(listing.name)
          raise Mistake.query_or_fragment(listing.place) if query_or_fragment?(listing.name)
        end
      end
    end
  end
end
