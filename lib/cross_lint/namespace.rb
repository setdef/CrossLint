# frozen_string_literal: true

module CrossLint
  def self.const_added(name)
    super
    # A hook, and not a private_constant in each file, so that a class someone
    # adds later is private with nothing to remember
    # (docs/contributors/design/public-ruby.md).
    private_constant(name) unless %i[ArtifactDeclaration Artifacts Mistake Rule Setting].include?(name)
  end
  private_class_method :const_added
end
