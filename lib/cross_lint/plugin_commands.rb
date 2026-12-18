# frozen_string_literal: true

module CrossLint
  class PluginCommands
    def initialize(spec)
      @spec = spec
    end

    def resolve(words, listing, built_in, helping: false)
      name = words.fetch(0)
      return refuse_unreadable(name, listing, helping) if listing.is_a?(Core::Mistake)

      plugin = listing.plugins.find { |listed| listed.name == name }
      raise error("#{name} is a plugin the configuration lists, and it adds no commands") if plugin&.manifest&.commands&.empty?
      return if plugin || unfetched(listing).include?(name)

      unlisted(name, words.fetch(1, nil), listing, built_in)
    end

    private def unfetched(listing)
      listing.unfetched.map do |plugin|
        # A shared plugin's name comes from its URL, so it is known unfetched.
        Core::SharedPlugin.plugin_name(plugin.name) #: String
      end
    end

    private def refuse_unreadable(word, mistake, helping)
      names = guesses(word, [])
      raise error("#{@spec.bin} has no command #{shown(word)}; did you mean #{Core::Spelling.list(names)}?") unless names.empty?

      raise mistake unless helping
    end

    private def unlisted(name, word, listing, built_in)
      if built_in.call.fetch(name, []).include?(word)
        raise error("#{name} #{word} is a command of the #{name} plugin, which #{listing.file} doesn't list")
      end

      others = listing.plugins.reject { |plugin| plugin.manifest.commands.empty? }.map(&:name) + unfetched(listing)
      names = guesses(name, others)
      raise error("#{@spec.bin} has no command #{shown(name)}, and the configuration lists no plugin of that name; " +
        (names.empty? ? "#{@spec.bin} --help lists the commands" : "did you mean #{Core::Spelling.list(names)}?"))
    end

    private def guesses(word, others)
      flag = "--#{word}" if flag_names.include?(word)
      [nearest(word, commands), nearest(word, others), flag].compact.uniq
    end

    private def flag_names = CommandLine.global_flags(@spec).flat_map(&:long)

    private def commands = @spec.cmd.subcommands.keys

    private def nearest(word, known) = Core::Spelling.nearest(word, known)

    private def shown(word) = CommandLine.shown(word)

    private def error(message) = CommandLine::Error.new(message)
  end
end
