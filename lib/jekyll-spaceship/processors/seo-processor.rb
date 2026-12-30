# frozen_string_literal: true

require 'digest'

module Jekyll::Spaceship
  # SEO (see cores/seo.rb): {% seo %} writes the tags of the page while
  # this processor is in the processors list; in the html stage, this
  # processor fills the tags a page's <head> is missing (Seo::Head), so a
  # theme without {% seo %} gets them too, and removes exact duplicates.
  class SeoProcessor < Processor
    priority :lowest

    def self.config
      {
        # fill the tags a page's <head> is missing (a theme without {% seo %})
        'inject' => true,
        # between the page title and the site title
        'separator' => ' | ',
        # the site tagline (or description) in the home page's title
        'tagline' => true,
        # drop_html: canonical URLs without .html (as the server serves them)
        'canonical' => { 'drop_html' => false },
        # without a description: the excerpt's or the first paragraph's
        # text; without an image: the first image of the content
        'fallbacks' => { 'description' => true, 'image' => true },
        # the most characters of a fallback description
        'description_length' => 160,
        # <link rel="alternate" hreflang> to the page's translations
        'hreflang' => true
      }
    end

    HEAD = /<head[\s>]/i.freeze

    def process?
      Type.html?(output_ext) && Manager.page_uses?(@page, self) && !redirect?(@page)
    end

    def html_may_apply?(html)
      Seo.settings(@page.site).inject && html.match?(HEAD)
    end

    def on_handle_html_document(doc)
      head = doc.at('head')
      return if head.nil? || !Seo.settings(@page.site).inject

      self.handled = Seo::Head.fill(head, elements(@page), left_out(@page, head))
    end

    # The page's tags: its cached result is out of date once they change
    # (front matter, site data, translations, the paginator)
    def cache_dependency(page, event)
      return nil unless event == :post_render && Type.html?(Manager.output_ext(page)) && Seo.settings(page.site).inject
      return nil if !Manager.page_uses?(page, self) || redirect?(page)

      elements = elements(page)
      "seo:#{Digest::SHA256.hexdigest(Marshal.dump(elements.map(&:to_a)))}"
    end

    private

    # What {% seo %} options left out: spaceship's tag says; jekyll-seo-tag
    # writes its title and canonical unless told not to, so what its
    # output lacks was left out
    def left_out(page, head)
      keys = Seo.left_out(page.site)[page.url].to_a
      return keys unless Seo.jekyll_seo_tag? && head.xpath('comment()').any? { |c| c.text.include?('Begin Jekyll SEO tag') }

      keys | %w[title rel:canonical]
    end

    def elements(page)
      Seo.elements(page.site, page.url, item: page) do
        pager = page.respond_to?(:pager) ? page.pager : nil
        [page.to_liquid, pager.respond_to?(:to_liquid) ? pager.to_liquid : nil]
      end
    end

    # jekyll-redirect-from's pages: a redirect, not a page
    def redirect?(page)
      data = page.respond_to?(:data) ? page.data : {}
      data['redirect_to'] || (data['redirect'].is_a?(Hash) && data['redirect']['to'])
    end
  end
end
