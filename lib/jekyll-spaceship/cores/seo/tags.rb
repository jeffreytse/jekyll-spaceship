# frozen_string_literal: true

require 'cgi'

module Jekyll::Spaceship
  module Seo
    # An element of the <head>: name (title, meta, link or script),
    # attributes in the order written, and the text of a title or script
    Element = Struct.new(:name, :attributes, :text)

    # The elements of a page's SEO tags, in jekyll-seo-tag's order, and
    # their HTML ({% seo %})
    module Tags
      VERIFICATIONS = {
        'google' => 'google-site-verification', 'bing' => 'msvalidate.01', 'alexa' => 'alexaVerifyID',
        'yandex' => 'yandex-verification', 'baidu' => 'baidu-site-verification',
        'facebook' => 'facebook-domain-verification'
      }.freeze
      FACEBOOK = [%w[admins fb:admins], %w[publisher article:publisher], %w[app_id fb:app_id]].freeze

      # Every element of the page (Meta), in order
      def self.of(meta)
        list = []
        list << Element.new('title', {}, meta.title) if meta.title
        list << meta_tag('name', 'generator', "Jekyll v#{Jekyll::VERSION}")
        list << meta_tag('property', 'og:title', meta.page_title) if meta.page_title
        list << meta_tag('name', 'author', meta.author['name']) if meta.author['name']
        list << meta_tag('property', 'og:locale', meta.locale)
        if meta.description
          list << meta_tag('name', 'description', meta.description)
          list << Element.new('meta', { 'name' => 'twitter:description', 'property' => 'og:description',
                                        'content' => meta.description })
        end
        if meta.absolute?
          list << link('canonical', meta.canonical_url)
          list << meta_tag('property', 'og:url', meta.canonical_url)
        end
        list << meta_tag('property', 'og:site_name', meta.site_title) if meta.site_title
        list.concat(image(meta))
        list.concat(video(meta))
        list.concat(type(meta))
        list << link('prev', meta.previous_url) if meta.previous_url
        list << link('next', meta.next_url) if meta.next_url
        list.concat(twitter(meta))
        list << meta_tag('name', 'fediverse:creator', meta.fediverse_creator) if meta.fediverse_creator
        list.concat(facebook(meta.site.config['facebook']))
        list.concat(verifications(meta.site.config))
        list.concat(alternates(meta))
        list << Element.new('script', { 'type' => 'application/ld+json' }, JsonLd.script(JsonLd.of(meta)))
        list
      end

      # The HTML of elements, as {% seo %} writes it
      def self.html(elements)
        out = +"<!-- Begin SEO tags (jekyll-spaceship) -->\n"
        elements.each { |element| out << to_html(element) << "\n" }
        out << '<!-- End SEO tags (jekyll-spaceship) -->'
      end

      def self.to_html(element)
        attributes = element.attributes.map { |key, value| %( #{key}="#{escape(value)}") }.join
        case element.name
        when 'title' then "<title>#{escape(element.text)}</title>"
        when 'script' then "<script#{attributes}>\n#{element.text}\n</script>"
        else "<#{element.name}#{attributes} />"
        end
      end

      def self.escape(value)
        CGI.escapeHTML(value.to_s)
      end

      def self.meta_tag(kind, key, content)
        Element.new('meta', { kind => key, 'content' => content.to_s })
      end

      def self.link(rel, href)
        Element.new('link', { 'rel' => rel, 'href' => href })
      end

      def self.image(meta)
        image = meta.image
        return [] unless image

        list = [meta_tag('property', 'og:image', image['path'])]
        %w[height width alt].each do |key|
          list << meta_tag('property', "og:image:#{key}", image[key]) if image[key]
        end
        list
      end

      def self.video(meta)
        video = meta.video
        return [] unless video

        list = [meta_tag('property', 'og:video', video['url'])]
        %w[secure_url type width height].each do |key|
          list << meta_tag('property', "og:video:#{key}", video[key]) if video[key]
        end
        list
      end

      def self.type(meta)
        return [meta_tag('property', 'og:type', 'website')] unless meta.article? && meta.date_published

        list = [meta_tag('property', 'og:type', 'article'),
                meta_tag('property', 'article:published_time', meta.date_published)]
        list << meta_tag('property', 'article:modified_time', meta.date_modified) if meta.date_modified
        list
      end

      def self.twitter(meta)
        image = meta.image
        list = [meta_tag('name', 'twitter:card', meta.twitter_card)]
        list << meta_tag('name', 'twitter:image', image['path']) if image
        list << meta_tag('name', 'twitter:image:alt', image['alt']) if image && image['alt']
        list << meta_tag('name', 'twitter:title', meta.page_title) if meta.page_title
        if meta.twitter
          list << meta_tag('name', 'twitter:site', "@#{meta.twitter_site}") if meta.twitter_site
          list << meta_tag('name', 'twitter:creator', "@#{meta.author_twitter}") if meta.author_twitter
        end
        list
      end

      def self.facebook(facebook)
        return [] unless facebook.is_a?(Hash)

        FACEBOOK.filter_map { |key, property| meta_tag('property', property, facebook[key]) if facebook[key] }
      end

      def self.verifications(config)
        codes = config['webmaster_verifications']
        if codes.is_a?(Hash)
          VERIFICATIONS.filter_map { |key, name| meta_tag('name', name, codes[key]) if codes[key] }
        elsif config['google_site_verification']
          [meta_tag('name', 'google-site-verification', config['google_site_verification'])]
        else
          []
        end
      end

      def self.alternates(meta)
        meta.alternates.map do |lang, href|
          Element.new('link', { 'rel' => 'alternate', 'hreflang' => lang, 'href' => href })
        end
      end

      private_class_method :meta_tag, :link, :image, :video, :type, :twitter, :facebook, :verifications, :alternates
    end
  end
end
