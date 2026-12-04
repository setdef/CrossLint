# frozen_string_literal: true

require_relative "checking"

module CrossLint
  module Core
    class LoadProject
      # crosslint PLUGIN COMMAND must never be read two ways, so a command
      # can't be named as CrossLint's words are, nor a plugin that adds
      # commands as CrossLint's commands are; and a command with no step
      # to tell its name to would do nothing.
      class CommandCheck
        include Checking

        # What a command of a plugin is called: lowercase letters, digits, and -.
        COMMAND = /\A[a-z0-9-]+\z/

        def initialize(reserved:, reserved_flags:)
          @reserved = reserved + RESERVED
          @reserved_flags = reserved_flags
        end

        def call(plugin)
          manifest = plugin.manifest
          commands = manifest.commands
          first = commands.first
          return unless first

          commands.each do |command|
            check_name(command)
            check_flags(plugin, command)
          end
          name = plugin.name
          if @reserved.include?(name)
            fail_at(first, "plugin #{name} in #{plugin.folder} adds commands, and #{name} is reserved, as a command of CrossLint " \
              "or a name CrossLint keeps for one; rename the plugin's folder, since a plugin's name is its folder's name")
          end
          return unless manifest.steps.empty?

          fail_at(first, "command #{first.name.dump} has no step to do its work, and the plugin declares none; declare one with step NAME")
        end

        private def check_name(command)
          name = command.name
          fail_at(command, "command #{name.dump} has other characters than lowercase letters, digits, and -") unless name.match?(COMMAND)
          return unless name == "help"

          fail_at(command, "command \"help\" is the name of CrossLint's command help, which a plugin can't take; name the command something else")
        end

        # A flag of a command takes no name a global flag has, --help's, or
        # another flag of the command's, so a name always means one thing.
        private def check_flags(plugin, command)
          taken = @reserved_flags.to_h { |name| [name, "a global flag of CrossLint"] }
          taken["-h"] = taken["--help"] = "the flag that prints help"
          command.flags.each do |flag|
            names = flag.names
            clash = names.find { |name| taken.key?(name) }
            if clash
              fail_at(flag, "plugin #{plugin.name} in #{plugin.folder} gives command #{command.name.dump} the flag #{clash}, which is " \
                "#{taken.fetch(clash)}; name the flag another way")
            end
            names.each { |name| taken[name] = "the name of another flag of the command" }
          end
        end
      end
    end
  end
end
