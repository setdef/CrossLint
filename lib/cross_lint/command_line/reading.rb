# frozen_string_literal: true

require_relative "../core/spelling"

module CrossLint
  class CommandLine
    class Reading
      LONG = -> (flag) { flag.long.map { |name| "--#{name}" } }

      SHORT = -> (flag) { flag.short.map { |letter| "-#{letter}" } }

      def initialize(spec, argv, plugin_flags: nil, probing: false)
        @spec = spec
        @argv = argv
        @plugin_flags = plugin_flags
        @probing = probing
        @helping = helping?(argv)
        @declared = {}
        @flags = {}
        @words = []
      end

      def line
        @line ||= begin
          # --help and --version set @action, which stops the reading there, so a
          # mistake after either one is never read and the help still shows. With
          # --help or -h anywhere on the line, a mistake before it is skipped too,
          # since help never fails.
          read(@argv.dup)
          action = @action || :run #: :help | :version | :run
          given = @flags.keys
          base_flags.each do |flag|
            default = Flags.default(flag)
            @flags[Flags.long(flag)] ||= default if default
          end
          CommandLine.new(spec: @spec, action:, command: @command, topic: @topic, words: @words.freeze, flags: @flags.freeze, given: given.freeze)
        end
      end

      def known_flags = base_flags + declared_flags + built_in_flags

      private def helping?(argv) = argv.take_while { |word| word != "--" }.any? { |word| ["--help", "-h"].include?(word) }

      private def base_flags
        command = @command
        command ? command.flags + @spec.cmd.flags.select(&:global) : @spec.cmd.flags
      end

      private def find_flag(&matches)
        # The spec's flags come first, so the project is read for a plugin's
        # flags only when a flag isn't one of them.
        (base_flags + built_in_flags).find(&matches) || declared_flags.find(&matches)
      end

      private def built_in_flags = CommandLine.built_in_flags(@spec)

      private def declared_flags
        # Only the first reading asks, since the one for --project has no plugin_flags.
        asking = @plugin_flags
        return [] if @command || !asking || @words.size < 2

        @declared[@words.first(2)] ||= asking.call(@words.first(2), project)
      rescue Core::Mistake
        raise unless @helping

        []
      end

      private def project
        # --project can come after the flag that needs it, so the line is read once more.
        Reading.new(@spec, @argv, probing: true).line.value("project")
      end

      private def read(words)
        until words.empty? || @action
          word = words.shift
          if word == "--"
            return words.each { |argument| read_argument(argument) }
          elsif word.start_with?("--")
            read_long(word, words)
          elsif word.start_with?("-") && word.size > 1
            read_short(word.delete_prefix("-"), words)
          else
            read_argument(word)
          end
        end
      end

      private def read_long(word, words)
        typed, value = word.split("=", 2) #: [String, String?]
        flag = flag_for(typed, LONG)
        return unless flag

        value ||= words.shift if Flags.value(flag)
        set(flag, value)
      end

      private def read_short(letters, words)
        until letters.empty? || @action
          letter = letters[0]
          letters = letters[1..]
          flag = flag_for("-#{letter}", SHORT)
          return unless flag
          next set(flag, nil) unless Flags.value(flag)

          set(flag, letters.empty? ? words.shift : letters)
          letters = ""
        end
      end

      private def flag_for(typed, spelling)
        flag = find_flag { |known| spelling.call(known).include?(typed) }
        return flag if flag || @probing || @helping

        raise Error, unknown_flag(typed, known_flags.flat_map(&spelling))
      end

      private def set(flag, value)
        long = Flags.long(flag)
        return @action = :help if flag.long == HELP.long
        return @action = :version if flag.long == VERSION.long

        if Flags.value(flag)
          @flags[long] = flag_value(flag, value)
        else
          raise Error, "--#{long} takes no value; remove =#{shown(value)}" if value

          @flags[long] = true
        end
      rescue Error
        raise unless @helping
      end

      private def flag_value(flag, value)
        raise Error, "--#{Flags.long(flag)} takes a value, as in #{Flags.usage(flag)}" unless value
        choices = Flags.choices(flag)
        return value if choices.nil? || choices.include?(value)

        raise Error, "--#{Flags.long(flag)} takes #{Core::Spelling.list(choices)}, not #{shown(value)}"
      end

      private def read_argument(word)
        return read_topic(word) if @command&.name == "help"
        # A word that is none of CrossLint's commands may be a plugin's name, or
        # its command's, which the plugins the project lists say, so it is kept
        # for the caller, with the words after it.
        return @words << word unless @command || own_command?(word)
        raise Error, "#{scope} takes no arguments; remove #{shown(word)}" if @command

        @command = spec_command(word)
      end

      private def own_command?(word) = (@words.empty? && spec_command(word)) ? true : false

      private def read_topic(word)
        raise Error, "#{scope} takes one command at most; remove #{shown(word)}" if @topic
        return @words << word if @words.any?

        # The command help explains is one of the program's, so the program's
        # --help is what lists the commands, not help's own.
        @topic = spec_command(word)
        @words << word unless @topic
      end

      private def spec_command(word) = @spec.cmd.subcommands[word]

      private def unknown_flag(name, names) = suggest("#{scope} has no flag #{shown(name)}", name, names, scope)

      private def suggest(message, typed, names, where)
        guess = Core::Spelling.nearest(typed, names)
        return "#{message}; did you mean #{guess}?" if guess

        "#{message}; #{where} --help lists them"
      end

      private def scope
        command = @command
        (command ? [@spec.bin, command.name] : [@spec.bin, *@words]).join(" ")
      end

      private def shown(word) = CommandLine.shown(word)
    end
  end
end
