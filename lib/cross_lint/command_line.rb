# frozen_string_literal: true

require_relative "core/spelling"

module CrossLint
  class CommandLine
    class Error < StandardError; end

    HELP = UsageSpec::Flag.new(short: "h", long: "help", value: nil, help: "Print help", long_help: nil,
      choices: nil, default: nil, global: true)
    VERSION = UsageSpec::Flag.new(short: "V", long: "version", value: nil, help: "Print version", long_help: nil,
      choices: nil, default: nil, global: true)

    def self.built_in_flags(spec) = [HELP, VERSION].reject { |flag| spec.flags.any? { |declared| declared.long == flag.long } }

    def self.global_flags(spec) = spec.global_flags + built_in_flags(spec)

    def self.shown(word) = word.match?(/\A[!-~]+\z/) ? word : word.dump

    attr_reader :action

    attr_reader :command

    attr_reader :flags

    attr_reader :spec

    attr_reader :topic

    attr_reader :words

    def initialize(spec, argv, plugin_flags: nil, probing: false)
      @spec = spec
      @argv = argv
      @plugin_flags = plugin_flags
      @probing = probing
      @helping = helping?(argv)
      @declared = {}
      @flags = {}
      @words = []
      # --help and --version set @action, which stops the reading there, so a
      # mistake after either one is never read and the help still shows. With
      # --help or -h anywhere on the line, a mistake before it is skipped too,
      # since help never fails.
      read(argv.dup)
      @action ||= :run
      @given = @flags.keys
      base_flags.each { |flag| @flags[flag.long] ||= flag.default if flag.default }
    end

    def value(long)
      value = flags[long]
      case value
      when String then value
      end
    end

    def given?(long) = @given.include?(long)

    def start = value("project") || Dir.pwd

    def asks_for_help? = action == :help || command&.name == "help"

    def known_flags = base_flags + declared_flags + built_in_flags

    private def helping?(argv) = argv.take_while { |word| word != "--" }.any? { |word| ["--help", "-h"].include?(word) }

    private def base_flags
      command = @command
      command ? command.flags + @spec.global_flags : @spec.flags
    end

    private def find_flag(&matches)
      # The spec's flags come first, so the project is read for a plugin's
      # flags only when a flag isn't one of them.
      (base_flags + built_in_flags).find(&matches) || declared_flags.find(&matches)
    end

    private def built_in_flags = self.class.built_in_flags(@spec)

    private def declared_flags
      # Only the first reading asks, since the one for --project has no plugin_flags.
      asking = @plugin_flags
      return [] unless asking && @command.nil? && @words.size >= 2

      @declared[@words.first(2)] ||= asking.call(@words.first(2), project)
    rescue Core::Mistake
      raise unless @helping

      []
    end

    private def project
      # --project can come after the flag that needs it, so the line is read once more.
      self.class.new(@spec, @argv, probing: true).value("project")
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

    LONG = -> (flag) { "--#{flag.long}" }

    SHORT = -> (flag) { "-#{flag.short}" if flag.short }

    private def read_long(word, words)
      typed, value = word.split("=", 2) #: [String, String?]
      flag = flag_for(typed, LONG)
      return unless flag

      value ||= words.shift if flag.value
      set(flag, value)
    end

    private def read_short(letters, words)
      until letters.empty? || @action
        letter = letters[0]
        letters = letters[1..]
        flag = flag_for("-#{letter}", SHORT)
        return unless flag
        next set(flag, nil) unless flag.value

        set(flag, letters.empty? ? words.shift : letters)
        letters = ""
      end
    end

    private def flag_for(typed, spelling)
      flag = find_flag { |known| spelling.call(known) == typed }
      return flag if flag || @probing || @helping

      raise Error, unknown_flag(typed, known_flags.filter_map(&spelling))
    end

    private def set(flag, value)
      return @action = :help if flag.long == HELP.long
      return @action = :version if flag.long == VERSION.long

      if flag.value
        @flags[flag.long] = flag_value(flag, value)
      else
        raise Error, "--#{flag.long} takes no value; remove =#{shown(value)}" if value

        @flags[flag.long] = true
      end
    rescue Error
      raise unless @helping
    end

    private def flag_value(flag, value)
      raise Error, "--#{flag.long} takes a value, as in #{flag.usage}" unless value
      choices = flag.choices
      return value if choices.nil? || choices.include?(value)

      raise Error, "--#{flag.long} takes #{Core::Spelling.list(choices)}, not #{shown(value)}"
    end

    private def read_argument(word)
      return read_topic(word) if @command&.name == "help"
      # A word that is none of CrossLint's commands may be a plugin's name, or
      # its command's, which the plugins the project lists say, so it is kept
      # for the caller, with the words after it.
      return @words << word if @command.nil? && (@words.any? || spec_command(word).nil?)
      raise Error, "#{scope} takes no arguments; remove #{shown(word)}" if @command

      @command = spec_command(word)
    end

    private def read_topic(word)
      raise Error, "#{scope} takes one command at most; remove #{shown(word)}" if @topic
      return @words << word if @words.any?

      # The command help explains is one of the program's, so the program's
      # --help is what lists the commands, not help's own.
      @topic = spec_command(word)
      @words << word unless @topic
    end

    private def spec_command(word) = @spec.commands.find { |command| command.name == word }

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

    private def shown(word) = self.class.shown(word)
  end
end
