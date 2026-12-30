# frozen_string_literal: true

# jekyll-seo-tag, which some specs load in this process (plugins:
# [jekyll-seo-tag]), replaces jekyll-spaceship's {% seo %} for the rest of
# the run. SEO specs use jekyll-spaceship's tag, and put back the one they
# found.
module SeoHelpers
  def self.use_spaceship_tag
    saved = Liquid::Template.tags['seo']
    Liquid::Template.register_tag('seo', Jekyll::Spaceship::Seo::Tag)
    saved
  end

  def self.restore_tag(saved)
    Liquid::Template.register_tag('seo', saved) if saved
  end
end
