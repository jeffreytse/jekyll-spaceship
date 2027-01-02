# frozen_string_literal: true

module Jekyll::Spaceship
  module Seo
    # The SEO values of a page, as jekyll-seo-tag works them out, from the
    # same config and front matter: page and site title (`title`, `name`,
    # `tagline`, `description`, `title_category`), `description` (else the
    # excerpt), `author` (a name, a map, a key of site.data.authors, or the
    # site's), `image` (a path or a map), `date`, `last_modified_at`, the
    # `seo:` map (`name`, `type`, `links`, `date_modified`), `lang`,
    # `locale`, `logo`, `social`, `twitter`, `canonical_url` and the
    # paginator; besides, `video` (a URL or a map), the author's and
    # `social:` `fediverse` handle. Text is plain (Text); URLs follow Urls.
    #
    # What differs, each a fix (README: "SEO"): a fallback description and
    # image from the content, JSON-LD types that fit the page, no build
    # time as a document's date, the tagline in the home page title, a
    # Twitter creator only from a handle, the site as the publisher.
    class Meta
      HOME = %r{\A/(index\.html?)?\z}.freeze
      HOME_OR_ABOUT = %r{\A/(about/)?(index\.html?)?\z}.freeze
      ARTICLE_TYPES = %w[Article BlogPosting NewsArticle TechArticle ScholarlyArticle Report SocialMediaPosting
                         LiveBlogPosting].freeze
      ENTITY_TYPES = (ARTICLE_TYPES + %w[CreativeWork]).freeze
      AUTHOR_TYPES = %w[Organization Person].freeze
      PAGINATOR_MESSAGE = 'Page %<current>s of %<total>s for '
      MAX_WORDS = 100
      HANDLE = /\A@?\w{1,15}\z/.freeze
      # a fediverse handle: @user@domain, the first @ optional
      FEDIVERSE = /\A@?[\w.\-]+@[a-z0-9\-]+(?:\.[a-z0-9\-]+)+\z/i.freeze
      VIDEO_TYPES = { '.mp4' => 'video/mp4', '.m4v' => 'video/mp4', '.webm' => 'video/webm', '.ogg' => 'video/ogg',
                      '.ogv' => 'video/ogg' }.freeze

      attr_reader :site, :page, :paginator, :settings

      # page: the page's Liquid object (a Hash or a Drop); paginator: the
      # page's `paginator` Liquid object, or nil; content: the rendered
      # content of the page, for the fallbacks
      def initialize(site, page, paginator, shared = Seo.shared(site), content: nil)
        @site = site
        @page = page
        @paginator = paginator
        @settings = shared.settings
        @text = shared.text
        @urls = shared.urls
        @config = site.config
        @memo = {}
        @content = content.is_a?(String) ? content : nil
      end

      def url
        @page['url'].to_s
      end

      def separator
        @settings.separator
      end

      def site_title
        memo(:site_title) { plain(@config['title'] || @config['name']) }
      end

      def site_tagline
        memo(:site_tagline) { plain(@config['tagline']) }
      end

      def site_description
        memo(:site_description) { plain(@config['description']) }
      end

      # The page title alone: `title` (with `title_category`), else the
      # site title
      def page_title
        memo(:page_title) do
          title = plain(@page['title'])
          category = plain(@page['title_category'])
          if title && category && title != category
            "#{title}#{separator}#{category}"
          else
            title || category || site_title
          end
        end
      end

      # The <title>: the page title and the site title; on a page without
      # its own title, the site title and its tagline (or description);
      # "Page 2 of 3 for " ahead on later pages of a paginator
      def title
        memo(:title) do
          tagline = @settings.tagline ? (site_tagline || site_description) : nil
          title = if site_title && page_title != site_title
                    "#{page_title}#{separator}#{site_title}"
                  elsif site_title && tagline
                    "#{site_title}#{separator}#{tagline}"
                  else
                    page_title || site_title
                  end
          title && "#{page_number}#{title}"
        end
      end

      def name
        memo(:name) do
          if seo['name']
            plain(seo['name'])
          elsif home_or_about?
            plain(social['name']) || site_title
          end
        end
      end

      # `description`, else the excerpt's or the first paragraph's text,
      # cut at description_length, else the site's description
      def description
        memo(:description) do
          own = plain(@page['description'])
          max = (@page['seo_description_max_words'] || MAX_WORDS).to_i
          if own
            Text.words(own, max)
          elsif !@settings.description_fallback
            Text.words(plain(excerpt) || site_description, max)
          elsif home? || @paginator
            # the home page is the site's; a list's text is its items'
            Text.words(site_description, max) || (home? ? trimmed(@text.first_paragraph(@content)) : nil)
          else
            trimmed(plain(excerpt)) || trimmed(@text.first_paragraph(@content)) ||
              Text.words(site_description, max)
          end
        end
      end

      # The resolved author: { 'name' => ..., ... }, or {}
      def author
        memo(:author) { Author.resolve(@page, @config, @site.data) }
      end

      # The Twitter handle of the author, without @: `twitter`, else the
      # name when it is a handle
      def author_twitter
        twitter = author['twitter']
        twitter = author['name'] if twitter.nil? && author['name'].to_s.match?(HANDLE)
        twitter.is_a?(String) ? twitter.sub(/\A@/, '') : nil
      end

      # The fediverse handle of the author (`fediverse`), else of the
      # site (`social: fediverse:`), as @user@domain; a handle of another
      # form is warned of, and none is written
      def fediverse_creator
        memo(:fediverse_creator) do
          own = author['fediverse']
          handle = own.to_s.strip.empty? ? social['fediverse'] : own
          handle = handle.to_s.strip
          if handle.empty?
            nil
          elsif handle.match?(FEDIVERSE)
            handle.start_with?('@') ? handle : "@#{handle}"
          else
            Seo.warn_once(@site, "the fediverse handle #{handle.inspect} is not @user@domain " \
                                 '(e.g. @you@mastodon.social); no fediverse:creator is written')
            nil
          end
        end
      end

      # The page's `video` (a URL, or a map of `url`, `secure_url`, `type`,
      # `width` and `height`): { 'url' => escaped absolute URL,
      # 'secure_url' => ..., 'type' => ..., 'width' => ..., 'height' => ... }
      # without the keys it has none of, or nil
      def video
        memo(:video) do
          value = @page['video']
          hash = value.is_a?(Hash) ? value : { 'url' => value }
          url = hash['url'].is_a?(String) && !hash['url'].strip.empty? ? absolute_url(hash['url'].strip) : nil
          next nil unless url

          secure = hash['secure_url'].is_a?(String) ? absolute_url(hash['secure_url'].strip) : nil
          secure ||= url if url.start_with?('https:')
          { 'url' => url, 'secure_url' => secure, 'type' => (hash['type'] || video_type(url))&.to_s,
            'width' => hash['width'], 'height' => hash['height'] }.compact
        end
      end

      # Plain text of a value (Text#plain), or nil
      def plain(value)
        @text.plain(value)
      end

      # The escaped absolute URL of a path of the site, a path relative to
      # the page or a URL
      def absolute_url(raw)
        @text.uri_escape_text(image_url(raw))
      end

      # { 'path' => escaped absolute URL, ... the image map's keys }, or nil
      def image
        memo(:image) do
          value = @page['image']
          hash = case value
                 when Hash then { 'path' => nil }.merge(value)
                 when String then { 'path' => value }
                 else { 'path' => nil }
                 end
          raw = hash['path'] || hash['facebook'] || hash['twitter']
          url = raw && image_url(raw)
          if raw.nil? && @settings.image_fallback
            src = Text.first_image(@content)
            url = src && content_url(src)
            hash = { 'path' => src } if src
          end
          # last, the page's artwork for link previews (artwork-processor)
          if url.nil? && (artwork = artwork_image)
            hash = artwork
            url = image_url(artwork['path'])
          end
          url ? hash.merge('path' => @text.uri_escape_text(url)) : nil
        end
      end

      # Types link previews show: not SVG
      PREVIEW_TYPES = %w[image/png image/jpeg image/webp image/gif].freeze

      # { 'path', 'width', 'height', 'alt' } of the first artwork of the
      # page made for SEO, in a type link previews show, or nil
      def artwork_image
        artwork = @page['artwork']
        return unless artwork.is_a?(Hash)

        image = artwork.values.find do |value|
          value.is_a?(Hash) && value['seo'] == true && PREVIEW_TYPES.include?(value['type']) && value['url'].is_a?(String)
        end
        image && { 'path' => image['url'], 'width' => image['width'], 'height' => image['height'],
                   'alt' => image['alt'] }.compact
      end

      def date_published
        memo(:date_published) { xmlschema(own_date) }
      end

      def date_modified
        memo(:date_modified) do
          modified = @page['last_modified_at']
          modified = modified.to_liquid if modified.respond_to?(:to_liquid)
          xmlschema(seo['date_modified'] || modified || own_date)
        end
      end

      # The schema.org type: `seo: type:`, else WebSite (home page),
      # BlogPosting (post) or WebPage
      def type
        memo(:type) do
          if seo['type']
            seo['type'].to_s
          elsif home?
            'WebSite'
          elsif @page['collection'] == 'posts'
            'BlogPosting'
          else
            'WebPage'
          end
        end
      end

      def article?
        ARTICLE_TYPES.include?(type)
      end

      def main_entity?
        ENTITY_TYPES.include?(type)
      end

      def links
        memo(:links) { seo['links'] || (home_or_about? ? social['links'] : nil) }
      end

      def logo
        memo(:logo) do
          logo = @config['logo']
          logo && @text.uri_escape_text(@urls.absolute(logo.to_s))
        end
      end

      # Who publishes: the site (social name or title), else the author
      def publisher_name
        plain(social['name']) || site_title || author['name']
      end

      def lang
        @page['lang'] || @config['lang'] || 'en_US'
      end

      def locale
        (@page['locale'] || @config['locale'] || lang).to_s.tr('-', '_')
      end

      # `canonical_url` (made absolute), else the page's own URL
      def canonical_url
        memo(:canonical_url) do
          own = @page['canonical_url'].to_s.strip
          if own.empty?
            @urls.canonical(url)
          else
            base = @config['baseurl'].to_s.chomp('/')
            own = own.delete_prefix(base) if !base.empty? && own.start_with?("#{base}/")
            @urls.absolute(own)
          end
        end
      end

      # Whether URLs are absolute: the site has a `url`
      def absolute?
        @urls.absolute?
      end

      def previous_url
        paged_url('previous_page')
      end

      def next_url
        paged_url('next_page')
      end

      def twitter
        @config['twitter']
      end

      # The site's Twitter handle, without @, or nil
      def twitter_site
        value = twitter.is_a?(Hash) ? twitter['username'] : twitter
        value.is_a?(String) && !value.strip.empty? ? value.strip.sub(/\A@/, '') : nil
      end

      def twitter_card
        page_card = @page['twitter'].is_a?(Hash) ? @page['twitter']['card'] : nil
        site_card = twitter.is_a?(Hash) ? twitter['card'] : nil
        image ? (page_card || site_card || 'summary_large_image') : 'summary'
      end

      # [[hreflang, URL], ...] of the page's translations, itself included
      def alternates
        memo(:alternates) do
          next [] unless @settings.hreflang && absolute?

          Translations.index(@site)[url].to_a.map { |lang, path| [lang, @urls.canonical(path)] }
        end
      end

      private

      def memo(key)
        return @memo[key] if @memo.key?(key)

        @memo[key] = yield
      end

      def trimmed(text)
        Text.trim(text, @settings.description_length)
      end

      def excerpt
        @page['excerpt']
      end

      def seo
        @page['seo'].is_a?(Hash) ? @page['seo'] : {}
      end

      def social
        @config['social'].is_a?(Hash) ? @config['social'] : {}
      end

      def home?
        url.match?(HOME)
      end

      def home_or_about?
        url.match?(HOME_OR_ABOUT)
      end

      # The page's own date: not the build time Jekyll gives an undated
      # document
      def own_date
        date = @page['date']
        date.nil? || date.equal?(@site.time) ? nil : date
      end

      def xmlschema(date)
        date && @text.xmlschema(date)
      end

      def page_number
        return nil unless @paginator && @paginator['page']

        current = @paginator['page'].to_i
        return nil if current <= 1
        # a title pagination (paginate-processor) numbered already
        return nil if @page['paginated'].is_a?(Hash) && plain(@page['title']).to_s.match?(/(?<!\d)#{current}(?!\d)/)

        message = @config['seo_paginator_message'] || PAGINATOR_MESSAGE
        format(message, current: current, total: @paginator['total_pages'])
      end

      def paged_url(key)
        return nil unless @paginator && @paginator[key]

        @urls.absolute(@paginator["#{key}_path"])
      end

      # The absolute URL of a src of rendered content: a root path has the
      # baseurl already
      def content_url(src)
        return "#{URI.parse(@config['url'].to_s).scheme || 'https'}:#{src}" if src.start_with?('//')
        return image_url(src) unless src.start_with?('/')

        root = @config['url'].to_s.chomp('/')
        root.empty? ? src : Addressable::URI.parse(root + src).normalize.to_s
      rescue URI::InvalidURIError, Addressable::URI::InvalidURIError
        src
      end

      def video_type(url)
        VIDEO_TYPES[File.extname(Addressable::URI.parse(url).path.to_s).downcase]
      rescue Addressable::URI::InvalidURIError
        nil
      end

      # An absolute URL: a path of the site, or relative to the page
      def image_url(raw)
        return raw unless raw.is_a?(String)
        return raw if Addressable::URI.parse(raw).absolute?
        return @urls.absolute(raw) if raw.start_with?('/')

        dir = url.end_with?('/') ? url : File.dirname(url)
        @urls.absolute(File.join(dir, raw))
      rescue Addressable::URI::InvalidURIError
        raw
      end
    end
  end
end
