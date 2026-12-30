# frozen_string_literal: true

module Jekyll::Spaceship
  module Feed
    # Fills in the feed pages Generator added, once every page is rendered:
    # each lists its newest `limit` items; an entry of a document in
    # several feeds is read once, and its content made safe once (Content).
    module Writer
      def self.finish(site)
        build = Feed.builds.delete(site)
        return if build.nil?

        filters = Filters.new(site)
        content = Content.new(site, build.settings.safe)
        entries = {}.compare_by_identity
        head = Writer.head(site, build.settings, filters)
        build.feeds.each do |feed|
          listed = Writer.listed(feed).map do |doc|
            entry = entries[doc] ||= Entry.new(Writer.rendered(site, doc), site, filters)
            [entry, entry.content(content, feed.excerpt_only)]
          end
          feed.page.output = Xml.feed(Writer.feed_head(site, feed, head, listed, filters), listed)
        end
      end

      # What every feed of the site has
      def self.head(site, settings, filters)
        config = site.config
        present = ->(value) { !value.nil? && value != false }
        {
          stylesheet: File.exist?(site.in_source_dir('feed.xslt.xml')) ? filters.url('/feed.xslt.xml') : nil,
          lang: present.call(config['lang']) ? filters.xml_escape(config['lang']) : nil,
          alternate: filters.url('/'),
          subtitle: present.call(config['description']) ? filters.xml_escape(config['description']) : nil,
          icon: settings.icon && filters.url(settings.icon),
          logo: settings.logo && filters.url(settings.logo),
          author: present.call(config['author']) ? site_author(config['author'], filters, present) : nil
        }
      end

      # The site's author, as the feed's: a name or a map, never looked up
      # in site.data.authors; `{% if %}` truth for email and uri
      def self.site_author(value, filters, present)
        return [filters.xml_escape(value), nil, nil] unless value.is_a?(Hash)

        name = value['name']
        name = '' unless Entry.present(name) && !name.is_a?(Hash) && !name.is_a?(Array)
        [filters.xml_escape(name), *[value['email'], value['uri']].map { |v| present.call(v) ? filters.xml_escape(v) : nil }]
      end

      def self.feed_head(site, feed, head, listed, filters)
        url = filters.url(feed.page.url)
        newest = listed.map(&:first).max_by(&:updated_at)
        head.merge(
          self: url, id: url, archive: !feed.archive.nil?,
          title: feed.title.nil? ? nil : filters.xml_escape(filters.smart(feed.title)),
          # the newest entry's: the feed changes when an entry does
          updated: newest ? newest.updated : filters.xmlschema(site.time),
          links: links(feed, filters)
        )
      end

      # RFC 5005 links: the subscription feed to its newest archive, an
      # archive to the feed and the archives around it
      def self.links(feed, filters)
        archives = feed.archives || feed.current&.archives || []
        return [] if archives.empty?

        href = ->(spec) { filters.url(spec.page ? spec.page.url : spec.path) }
        return [['prev-archive', href.call(archives.last)]] if feed.archive.nil?

        index = feed.archive
        links = [['current', href.call(feed.current)]]
        links << ['prev-archive', href.call(archives[index - 1])] if index.positive?
        links << ['next-archive', href.call(archives[index + 1])] if index + 1 < archives.size
        links
      end

      # The items an <entry> is written for: the newest `limit`; with
      # archives, at least the items no archive has
      def self.listed(feed)
        return feed.items unless feed.archive.nil?
        return feed.items.first(feed.limit) unless feed.paged

        # archives are in date order, whatever the feed's sort
        Items.newest_first(feed.items).first([feed.limit, feed.items.size % feed.paged].max)
      end

      # A document the build did not render (an incremental build renders
      # only what changed) is rendered here, for its content
      def self.rendered(site, doc)
        if doc.output.nil? && site.config['incremental']
          Jekyll::Renderer.new(site, doc, site.site_payload).run
        end
        doc
      end

      private_class_method :links
    end
  end
end
