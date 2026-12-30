# frozen_string_literal: true

module Jekyll::Spaceship
  # Atom feeds (README: "Feed"), written as jekyll-feed writes them, from
  # the same `feed:` config, with the same feed and entry ids, so readers
  # see nothing new when a site switches. Besides: content made safe for
  # feed readers (Content), a feed per tag, category or any field (group
  # feeds, with pagination's grouping), feeds of several collections with
  # where and sort, Jekyll's publish rules and archived feeds (RFC 5005).
  #
  # Generator adds the feed pages once the other generators have run; once
  # every page is rendered, FeedProcessor fills them in (Writer).
  module Feed
    PROCESSOR = 'Jekyll::Spaceship::FeedProcessor'

    # The feed-processor in the processors list, or nil
    def self.processor
      Manager.processors.find { |p| p.class.name == PROCESSOR }
    end

    def self.logger
      @logger ||= Logger.new('FeedProcessor')
    end
  end
end

require_relative 'feed/settings'
require_relative 'feed/filters'
require_relative 'feed/items'
require_relative 'feed/plan'
require_relative 'feed/content'
require_relative 'feed/entry'
require_relative 'feed/xml'
require_relative 'feed/writer'
require_relative 'feed/generator'
require_relative 'feed/meta_tag'
