# frozen_string_literal: true

require 'json'

module Jekyll::Spaceship
  # Writes a JSON search index of the site's posts. Opt-in: add
  # 'search-processor' to the jekyll-spaceship processors list.
  class SearchProcessor < Processor
    priority :lowest
    register :site, :post_write

    def self.config
      {
        'filename' => 'elastic-search.json',
        # front matter fields to publish; anything else stays private
        'fields' => %w[title date categories tags],
        # most characters of content per post, cut at a word; 0 = no limit
        'content_limit' => 0
      }
    end

    def process?
      true
    end

    def on_site_post_write(site)
      entries = site.posts.docs.map { |post| entry(site, post) }.compact
      File.write(File.join(site.dest, config['filename']), JSON.generate(entries))
    end

    private

    def entry(site, post)
      return if post.data['draft'] || post.data['search'] == false

      fields = Array(config['fields']).map(&:to_s)
      data = {}
      fields.each { |key| data[key] = plain(post.data[key]) if post.data.key?(key) }
      {
        'url' => "#{site.baseurl.to_s.chomp('/')}#{post.url}",
        'content' => limit(text(post.content))
      }.merge(data)
    end

    def text(html)
      Html.fragment(html.to_s).text.gsub(/[[:space:]]+/, ' ').strip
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
