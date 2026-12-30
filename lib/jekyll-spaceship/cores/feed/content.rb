# frozen_string_literal: true

require 'addressable/uri'

module Jekyll::Spaceship
  module Feed
    # The content of an entry, made safe for feed readers (README:
    # "Feed-safe content"). Readers run no script, drop styles and often
    # ignore xml:base, so what the processors put in a page for browsers
    # needs a form a reader can show:
    #
    # 1. the document's content (Jekyll's converted HTML, without layout,
    #    as jekyll-feed lists it) goes through the HTML stage of the
    #    processors in use, as the body of a page, so alerts, tabs, code
    #    titles... are what the page shows (Processor#handle_feed_content);
    # 2. each processor that has one runs its feed fallback,
    #    `on_handle_feed(body, url)`: an interactive map or diagram becomes
    #    an image or a link to the entry's URL, and so on (Fallback helps);
    # 3. then for every entry: <script>, <style>, <link>, <meta> and
    #    <template> are removed (with the assets the processors added),
    #    <noscript> keeps its content, on* attributes go, and relative
    #    href, src, srcset, poster and cite become absolute.
    #
    # A processor whose output needs a fallback adds `on_handle_feed`; the
    # rest needs nothing. Results are cached with the build cache.
    class Content
      REMOVED = 'script, style, link, meta, template'
      URL_ATTRIBUTES = %w[href src poster cite].freeze
      # a URL with a scheme (https:, mailto:, data:...)
      SCHEME = /\A[a-z][a-z\d+\-.]*:/i.freeze

      def initialize(site, safe)
        @site = site
        @safe = safe
        @memo = {}.compare_by_identity
      end

      # The content of a document, as HTML; url: its absolute URL
      def of(doc, url)
        @memo[doc] ||= begin
          html = doc.content.to_s
          if @safe
            # what the markdown stage left for the html stage (table refs)
            state = Manager.kept_page_state(doc)
            key = Cache.page_key(doc, :feed, "#{url}\0#{html}\0#{Marshal.dump(state)}")
            Cache.fetch(key) { Manager.with_page_state(doc, state) { safe(doc, html, url) } }
          else
            html
          end
        end
      end

      # The content is parsed as the body of a page: processors work on it
      # as on the page, and what they add to the head is left out
      def safe(doc, html, url)
        page = Html.parse("<!DOCTYPE html><html><head></head><body>#{html}</body></html>")
        body = page.at('body')
        markdown_blocks(doc, body)
        processors = Manager.processors
        changed = false
        processors.each do |processor|
          Manager.with_context(processor, doc) do
            changed = true if processor.handle_feed_content(doc, page, changed ? nil : html)
          end
        end
        processors.each do |processor|
          next unless processor.respond_to?(:on_handle_feed)

          Manager.with_context(processor, doc) { processor.on_handle_feed(body, url) }
        end
        clean(body, url)
        Html.serialize(body.children)
      end

      private

      # <script type="text/markdown"> blocks, converted as on the page
      def markdown_blocks(doc, body)
        body.css('script[type]').each do |node|
          type = Type.html_block_type(node['type'])
          converter = type && Manager.converter(doc, type)
          node.replace(Html.fragment_for(node, converter.convert(node.content))) if converter.is_a?(Jekyll::Converter)
        end
      end

      def clean(body, url)
        body.css(REMOVED).each(&:remove)
        body.css('noscript').each { |node| node.replace(node.children) }
        body.traverse do |node|
          next unless node.element?

          node.attribute_nodes.each do |attribute|
            name = attribute.name.downcase
            if name.start_with?('on')
              attribute.remove
            elsif URL_ATTRIBUTES.include?(name)
              attribute.value = Content.absolute(attribute.value, url)
            elsif name == 'srcset'
              attribute.value = srcset(attribute.value, url)
            end
          end
        end
      end

      def srcset(value, url)
        value.split(',').map do |candidate|
          src, descriptor = candidate.strip.split(/\s+/, 2)
          [Content.absolute(src.to_s, url), descriptor].compact.join(' ')
        end.join(', ')
      end

      # A URL resolved against base (an absolute URL, or a path when the
      # site has no url)
      def self.absolute(value, base)
        value = value.to_s.strip
        return value if value.empty? || value.match?(SCHEME)

        if base.match?(SCHEME)
          Addressable::URI.join(base, value).to_s
        else
          Addressable::URI.join("http://host#{base}", value).to_s.delete_prefix('http://host')
        end
      rescue Addressable::URI::InvalidURIError
        value
      end
    end

    # Helpers for processors' feed fallbacks (on_handle_feed)
    module Fallback
      # Replaces node with a link to url: in a paragraph of its own, unless
      # it is in one
      def self.link(node, url, text)
        doc = node.document
        link = doc.create_element('a', text)
        link['href'] = url
        if node.parent&.name == 'p'
          node.replace(link)
        else
          paragraph = doc.create_element('p')
          paragraph.add_child(link)
          node.replace(paragraph)
        end
        link
      end

      # The inline svgs of a diagram processor (css_class: its class)
      # become a link to the entry; its images stay
      def self.diagrams(body, url, css_class)
        name = css_class.to_s.split.first
        return if name.nil?

        body.css('svg').each { |svg| link(svg, url, 'View the diagram') if svg.classes.include?(name) }
      end
    end
  end
end
