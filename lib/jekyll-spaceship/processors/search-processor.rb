# frozen_string_literal: true

require 'json'

module Jekyll::Spaceship
  # Writes a JSON search index of the site's posts, and of the other
  # collections and pages configured. Opt-in: add 'search-processor' to the
  # jekyll-spaceship processors list.
  class SearchProcessor < Processor
    priority :lowest
    register :site, :post_write

    def self.config
      {
        'filename' => 'elastic-search.json',
        # front matter fields to publish; anything else stays private
        'fields' => %w[title date categories tags],
        # most characters of content per post, cut at a word; 0 = no limit
        'content_limit' => 0,
        # collections to index, in this order; only written ones have urls
        'collections' => %w[posts],
        # whether html pages are indexed too, after the collections
        'pages' => false
      }
    end

    def process?
      true
    end

    # files this processor writes after the site is rendered, by their
    # path under the destination (read by the link check)
    def written_files(_site)
      ["/#{config['filename']}"]
    end

    def on_site_post_write(site)
      entries = searchable(site).map { |item| entry(site, item) }.compact
      File.write(File.join(site.dest, config['filename']), JSON.generate(entries))
    end

    private

    def searchable(site)
      docs = Array(config['collections']).flat_map do |name|
        collection = site.collections[name.to_s]
        collection&.write? ? collection.docs : []
      end
      return docs unless config['pages']

      pages = site.pages.select { |page| page.output_ext == '.html' }
      docs + pages.sort_by(&:url)
    end

    def entry(site, item)
      return if item.data['draft'] || item.data['search'] == false

      fields = Array(config['fields']).map(&:to_s)
      data = {}
      fields.each { |key| data[key] = plain(item.data[key]) if item.data.key?(key) }
      {
        'url' => "#{site.baseurl.to_s.chomp('/')}#{item.url}",
        'content' => limit(text(item.content))
      }.merge(data)
    end

    # elements whose text is code or markup, not something to search
    NON_TEXT = 'script, style, noscript, template'

    # Parsed as the body of a document: a third faster than parsing a
    # fragment, which matters as every page of the site is parsed here
    def text(html)
      body = Html.parse("<!DOCTYPE html><html><head></head><body>#{html}</body></html>").at('body')
      body.css(NON_TEXT).each(&:remove)
      body.text.gsub(/[[:space:]]+/, ' ').strip
    end

    def limit(content)
      max = config['content_limit'].to_i
      return content if max <= 0 || content.length <= max

      cut = content[0, max + 1]
      space = cut.rindex(' ')
      (space ? cut[0, space] : content[0, max]).rstrip
    end

    def plain(value)
      value.respond_to?(:iso8601) ? value.iso8601 : value
    end
  end
end
