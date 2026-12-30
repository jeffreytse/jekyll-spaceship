# frozen_string_literal: true

module Jekyll::Spaceship
  module Seo
    # The author of a page, as jekyll-seo-tag finds it: the page's
    # `author`, else the first of its `authors`, else the site's `author`;
    # a name is looked up in site.data.authors for more (twitter, url...).
    module Author
      def self.resolve(page, config, data)
        sources = [page['author']]
        sources << page['authors'].first if page['authors'].is_a?(Array)
        sources << config['author']
        author = sources.find { |source| !source.to_s.empty? }
        case author
        when Hash then author
        when String
          authors = data['authors']
          extra = authors.is_a?(Hash) && authors[author].is_a?(Hash) ? authors[author] : {}
          { 'name' => author }.merge(extra)
        else {}
        end
      end
    end
  end
end
