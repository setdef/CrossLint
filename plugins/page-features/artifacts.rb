# frozen_string_literal: true

# The page components, found by the path pattern of the setting page, each
# with the feature file the setting feature gives as its piece. A
# placeholder of feature that page lacks would have no value for a page,
# so it is a mistake here rather than a fault at the first page.
class Artifacts < CrossLint::Artifacts
  DEFAULTS = { "page" => "src/pages/{path}.tsx", "feature" => "features/{path}.feature" }.freeze

  def declare(settings)
    found = {}
    settings.each do |setting|
      raise mistake("#{setting.name} is set twice; keep one", setting) if found.key?(setting.name)

      found[setting.name] = setting
    end
    page, feature = DEFAULTS.map { |name, default| setting_pattern(found[name], name, default) }
    lacking = feature.scan(/\{[^{}]*\}/).uniq - page.scan(/\{[^{}]*\}/)
    raise mistake("feature has #{lacking.first}, which page #{page.dump} doesn't, so a page gives it no value", found["feature"] || found["page"]) if lacking.any?

    [artifact("page", primary: page, pieces: { "feature" => feature })]
  end

  private def setting_pattern(setting, name, default)
    return default unless setting

    given = setting.arguments.first
    unless setting.arguments.size == 1 && given.is_a?(String) && setting.properties.empty? && setting.children.empty?
      raise mistake("#{name} takes one path pattern and nothing else, as in #{name} #{default.dump}", setting)
    end

    if given.empty? || given.start_with?("/") || given.match?(/\A[A-Za-z]:/) || given.split("/").include?("..")
      raise mistake("#{name} takes a path pattern inside the project, relative to its root, not #{given.dump}", setting)
    end
    refuse_what_isnt_a_pattern(setting, given)
    given.split("/").reject { it == "." }.join("/")
  end

  # artifact refuses a pattern it can't read, as a fault of this plugin, but
  # the file to correct is the project's configuration, which mistake names.
  private def refuse_what_isnt_a_pattern(setting, given)
    artifact(setting.name, primary: given)
  rescue => error
    raise mistake("#{setting.name} takes a path pattern, and CrossLint refused this one: #{error.message}", setting)
  end
end
