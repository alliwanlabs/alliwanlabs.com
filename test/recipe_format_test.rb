# Checks that every recipe in _recipes/ keeps the fixed form: the front matter the
# index and the layout read, and the six sections in their order. Also guards two
# decisions: recipes render with the labs-recipe layout, and the landing page does
# not link the library until that decision is reversed on purpose.
#
# Run: ruby test/recipe_format_test.rb
require "minitest/autorun"
require "yaml"

class RecipeFormatTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)

  REQUIRED_FRONT_MATTER = %w[title recipe x tools substrate pattern permalink].freeze
  SECTIONS = ["Before", "The recipe", "After", "When this works", "When this doesn't", "Pattern"].freeze
  LAYOUT = "labs-recipe".freeze

  Recipe = Struct.new(:file, :front, :body) do
    def name = File.basename(file)

    # Level-two headings in order, with the text under each one.
    def sections
      parts = body.split(/^##[ \t]+(.+?)[ \t]*$/)
      parts.drop(1).each_slice(2).map { |heading, text| [heading, text.to_s.strip] }
    end

    def section(heading) = sections.assoc(heading)&.last
  end

  def self.load_recipe(file)
    text = File.read(file)
    match = text.match(/\A---\s*\n(.*?)\n---\s*\n(.*)\z/m)
    return Recipe.new(file, nil, text) unless match

    Recipe.new(file, YAML.safe_load(match[1]) || {}, match[2])
  end

  def recipes
    @recipes ||= Dir.glob(File.join(ROOT, "_recipes", "*.md")).sort.map { |f| self.class.load_recipe(f) }
  end

  def config
    @config ||= YAML.safe_load(File.read(File.join(ROOT, "_config.yml")))
  end

  def default_recipe_layout
    scope = (config["defaults"] || []).find { |d| d.dig("scope", "type") == "recipes" }
    scope&.dig("values", "layout")
  end

  def test_there_are_recipes_to_check
    refute_empty recipes
  end

  def test_every_recipe_has_required_front_matter
    missing = recipes.flat_map do |r|
      next ["#{r.name}: no front matter block"] if r.front.nil?

      REQUIRED_FRONT_MATTER.reject { |k| present?(r.front[k]) }.map { |k| "#{r.name}: #{k}" }
    end
    assert_empty missing
  end

  def test_recipe_numbers_are_unique_and_match_filename
    numbers = recipes.map { |r| r.front.to_h["recipe"].to_s.to_i }
    assert_equal numbers.uniq, numbers, "two recipes share a number"
    wrong = recipes.reject do |r|
      prefix = r.name[/\A(\d{3})-/, 1]
      prefix && prefix.to_i == r.front.to_h["recipe"].to_s.to_i &&
        r.front.to_h["permalink"] == "/recipes/#{File.basename(r.name, '.md')}/"
    end
    assert_empty wrong.map(&:name), "number, file name and permalink must agree (NNN-slug.md)"
  end

  def test_every_recipe_has_the_six_sections_in_order
    wrong = recipes.reject { |r| r.sections.map(&:first) == SECTIONS }
                   .map { |r| "#{r.name}: #{r.sections.map(&:first).inspect}" }
    assert_empty wrong
  end

  def test_after_section_contains_a_number
    without = recipes.reject { |r| r.section("After").to_s.match?(/\d/) }
    assert_empty without.map(&:name), "After must report a measured result"
  end

  def test_when_this_doesnt_is_not_empty
    empty = recipes.select { |r| r.section("When this doesn't").to_s.gsub(/[^[:alnum:]]/, "").length < 40 }
    assert_empty empty.map(&:name), "When this doesn't must name a real failure case"
  end

  def test_recipes_use_the_labs_recipe_layout
    assert File.exist?(File.join(ROOT, "_layouts", "#{LAYOUT}.html")), "_layouts/#{LAYOUT}.html is missing"
    assert_equal LAYOUT, default_recipe_layout, "_config.yml default layout for recipes"
    overriding = recipes.reject { |r| (r.front.to_h["layout"] || LAYOUT) == LAYOUT }
    assert_empty overriding.map(&:name), "a recipe overrides the layout in its front matter"
  end

  def test_landing_page_does_not_link_recipes_yet
    landing = File.read(File.join(ROOT, "index.html"))
    links = landing.scan(/href=["']([^"']*)["']/i).flatten.select { |href| href.match?(/recipes/i) }
    assert_empty links, "the landing page links the recipe library; that is David's decision to make"
  end

  # Recipe pages and the recipe index had the jekyll-seo-tag output (canonical link,
  # og:url, JSON-LD) under the theme's page layout; they keep it under labs-page.
  def test_recipe_pages_keep_the_seo_tags
    base = File.read(File.join(ROOT, "_layouts", "labs-page.html"))
    assert_match(/\{%-?\s*seo\s+title=false\s*-?%\}/, base, "labs-page.html must emit the seo tag when asked")
    recipe_layout = File.read(File.join(ROOT, "_layouts", "labs-recipe.html"))
    assert_match(/\A---\n(?:.*\n)*?seo: true\n(?:.*\n)*?---/, recipe_layout, "labs-recipe.html must set seo: true")
    index = File.read(File.join(ROOT, "recipes.md"))
    assert_match(/\A---\n(?:.*\n)*?seo: true\n(?:.*\n)*?---/, index, "recipes.md must set seo: true")
  end

  private

  def present?(value)
    case value
    when nil then false
    when String then !value.strip.empty?
    when Array then !value.empty?
    else true
    end
  end
end
