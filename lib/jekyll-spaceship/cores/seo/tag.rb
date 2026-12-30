# frozen_string_literal: true

module Jekyll::Spaceship
  module Seo
    # {% seo %}: the SEO tags of the page (Tags), as jekyll-seo-tag writes
    # them, so themes (minima...) need no change. `title=false` leaves out
    # the <title>, `canonical=false` the canonical link, `tagline=false`
    # the tagline in the title of the home page. Nothing without
    # seo-processor in the processors list. Left to jekyll-seo-tag when it
    # is loaded: it registers its own tag.
    class Tag < Liquid::Tag
      # what an option leaves out (Head.keys)
      OPTIONS = { /\btitle=false\b/i => 'title', /\bcanonical=false\b/i => 'rel:canonical' }.freeze

      def initialize(tag_name, markup, parse_context)
        super
        @markup = markup
      end

      def render(context)
        page = context.registers[:page]
        return Seo.unused(context.registers[:site]) if Seo.processor.nil?
        return '' if page.nil?

        site = context.registers[:site]
        url = page['url'].to_s
        elements = Seo.elements(site, url, tagline: !@markup.match?(/\btagline=false\b/i)) do
          [page, context['paginator']]
        end
        left_out = OPTIONS.filter_map { |option, key| key if @markup.match?(option) }
        # the html stage leaves them out too
        Seo.left_out(site)[url] = left_out unless left_out.empty?
        Tags.html(elements.reject { |element| (Head.keys(element.name, element.attributes) & left_out).any? })
      end
    end

    # Without seo-processor, {% seo %} writes nothing: said once per build,
    # so a theme's tag doesn't silently lose a site its SEO tags
    def self.unused(site)
      Logger.new('SeoProcessor').warn(
        '{% seo %} writes nothing: add seo-processor to the processors of ' \
        'jekyll-spaceship in _config.yml, or use jekyll-seo-tag'
      ) if site && Logger.once?([:seo_tag, site.object_id, site.time])
      ''
    end

    # jekyll-seo-tag loaded first keeps its tag; loaded after, it replaces this
    Liquid::Template.register_tag('seo', Tag) unless defined?(::Jekyll::SeoTag)
  end
end
