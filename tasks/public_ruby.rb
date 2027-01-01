# frozen_string_literal: true

require "rbs"

# The classes, modules, and constants that CrossLint's public signatures
# declare, those in sig/ outside sig/_internal/, by their full names. A test
# compares them with the constants Ruby lets other code reach, and rake site
# with the class pages of the documentation site, so that the code, the
# signatures, and the site agree about what is public
# (docs/contributors/design/public-ruby.md).
module PublicRuby
  Declarations = RBS::AST::Declarations
  NAMESPACES = [Declarations::Class, Declarations::Module].freeze

  extend self

  def names(root) = declared(root).map(&:first).uniq.sort

  # What is wrong with the class pages of the site in `folder`, each as a
  # line: a page, in any version, for a class or module that isn't public,
  # and a public one with no page in trunk.
  def site_problems(root, folder)
    public_names = declared(root).filter_map { |name, declaration| name if NAMESPACES.include?(declaration.class) }.uniq
    pages = Dir.glob(["*/CrossLint.html", "*/CrossLint/**/*.html"], base: folder).sort.map { |page| page.delete_suffix(".html").split("/", 2) }
      .map { |version, path| [version, path.gsub("/", "::")] }
    pages.reject { |_, name| public_names.include?(name) }.map { |version, name| "#{name} has a page in #{version}, and no signature outside sig/_internal/ declares it" } +
      (public_names - pages.filter_map { |version, name| name if version == "trunk" }).map { |name| "#{name} has no page in trunk, and a signature outside sig/_internal/ declares it" }
  end

  private def declared(root)
    Dir.glob("sig/{cross_lint.rbs,cross_lint/**/*.rbs}", base: root).sort.flat_map do |file|
      _, _, declarations = RBS::Parser.parse_signature(RBS::Buffer.new(name: file, content: File.read(File.join(root, file))))
      declarations.flat_map { |declaration| walk(declaration, []) }
    end
  end

  private def walk(declaration, outer)
    nesting = [*outer, declaration.name.to_s]
    inside = NAMESPACES.include?(declaration.class) ? declaration.members.grep(Declarations::Base) : []
    [[nesting.join("::"), declaration], *inside.flat_map { |member| walk(member, nesting) }]
  end
end
