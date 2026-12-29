# frozen_string_literal: true

require 'cgi'
require 'set'
require 'gemoji'

module Jekyll::Spaceship
  class EmojiProcessor < Processor
    EMOJI_PATTERN = /(?<!\\):([\w+-]+?):/
    SKIPPED_TAGS = %w(script style textarea).freeze

    def self.config
      {
        'css' => {
          'class' => 'emoji'
        },
        'exclude' => 'code',
        'src' => 'https://github.githubassets.com/images/icons/emoji/'
      }
    end

    def html_may_apply?(html)
      html.match?(EMOJI_PATTERN) || Processor.entity_encoded?(html)
    end

    def on_handle_html_document(doc)
      emoji_filter(doc, config['exclude']) do |emoji|
        # mark current file has been handled
        self.handled = true

        css_class = CGI.escapeHTML(config['css']['class'].to_s)
        src = CGI.escapeHTML(File.join(config['src'].to_s, emoji.image_filename))

        # here is the replacement content
        "<img class=\"#{css_class}\""\
          " title=\":#{emoji.name}:\""\
          " alt=\":#{emoji.name}:\""\
          " raw=\"#{emoji.raw}\""\
          " src=\"#{src}\""\
          " style=\"vertical-align: middle; display: inline;"\
          " max-width: 1em; visibility: hidden;\""\
          " onload=\"this.style.visibility='visible'\""\
          " onerror=\"this.replaceWith(this.getAttribute('raw'))\">"
      end
    end

    # Replace emoji markups (e.g. :smile:) in text nodes only, so that
    # attribute values, scripts and excluded nodes are never touched.
    def emoji_filter(doc, selector)
      # in case of a page has no the body node, especially when your
      # page's layout field of front matter is nil or unavailable
      body = Html.body(doc)
      return if body.nil?

      excluded = excluded_text_nodes(body, selector)

      # an emoji markup needs a colon; filtering in Ruby is faster than
      # XPath contains()
      body.xpath('.//text()').each do |node|
        next unless node.content.include?(':')
        next if excluded.include?(node.pointer_id)
        next if node.ancestors.any? { |a| SKIPPED_TAGS.include?(a.name) }

        html = replace_emoji_text(node.content) { |emoji| yield emoji }
        next if html.nil?

        node.replace(Html.fragment_for(node, html))
      end
    end

    def excluded_text_nodes(body, selector)
      excluded = Set.new
      return excluded if selector.nil? || selector.to_s.strip.empty?
      body.css(selector).each do |node|
        node.xpath('.//text()').each { |t| excluded << t.pointer_id }
      end
      excluded
    end

    # Returns escaped html with emoji replaced, or nil if nothing changed.
    def replace_emoji_text(text)
      return nil unless text.include?(':')

      html = +''
      last = 0
      pos = 0
      replaced = false

      while (match = EMOJI_PATTERN.match(text, pos))
        emoji = Emoji.find_by_alias(match[1])
        result = emoji.nil? ? nil : yield(emoji)
        if result.nil?
          # reuse the trailing colon, e.g. ":foo:smile:"
          pos = match.end(0) - 1
          next
        end
        html << CGI.escapeHTML(text[last...match.begin(0)]) << result
        last = pos = match.end(0)
        replaced = true
      end

      return nil unless replaced
      html << CGI.escapeHTML(text[last..-1])
    end
  end
end
