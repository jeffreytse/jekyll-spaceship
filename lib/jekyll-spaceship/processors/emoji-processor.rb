# frozen_string_literal: true

require 'cgi'
require 'set'
require 'gemoji'

module Jekyll::Spaceship
  # Emoji from :shortcodes:, as Unicode characters (the default) or as
  # images (format: image).
  class EmojiProcessor < Processor
    # After the media processor, and before the figure processor, so
    # figure captions get emoji, and the image and anchor processors,
    # which read what emoji become
    priority 12

    # An escaped shortcode (\:smile:) in markdown: Kramdown drops the
    # backslash, so the markdown stage puts this invisible word joiner
    # after the colon instead, and the html stage takes it out again
    ESCAPE_MARK = "\u2060"
    ESCAPED = /\\:([\w+-]+):/.freeze
    # group 1: the escape mark, group 2: the name
    EMOJI_PATTERN = /:(#{ESCAPE_MARK})?([\w+-]+?):/.freeze
    # A shortcode can't start right after one of these: key:x:y, 12:30:00
    WORD_BEFORE = /[\w\\:]/.freeze
    # Inline and display math, as MathJax reads it in text
    MATH = /(?<!\\)\$\$.+?(?<!\\)\$\$|(?<![\\$])\$[^$\n]+?(?<!\\)\$|\\\(.+?\\\)|\\\[.+?\\\]/m.freeze
    # Never emojified, whatever the exclude setting: code, raw text,
    # and markup where an element can't go
    SKIPPED_TAGS = %w(code pre kbd samp script style textarea svg math).to_set.freeze
    # and these, whatever the exclude setting: code block titles, plain text
    SKIPPED_SELECTORS = ['figure.code-block > figcaption'].freeze
    IMAGE_STYLE = 'height: 1em; width: auto; vertical-align: -0.1em;'

    def self.config
      {
        'format' => 'unicode',
        'css' => {
          'class' => 'emoji'
        },
        # CSS selectors skipped on top of code, pre, kbd and samp
        'exclude' => [],
        # images (format: image, and emoji with no Unicode character)
        'src' => 'https://github.githubassets.com/images/icons/emoji/'
      }
    end

    def self.normalize_config(config)
      config['format'] = config['format'].to_s.strip.downcase == 'image' ? 'image' : 'unicode'
      config['exclude'] = Array(config['exclude']).map(&:to_s).reject { |s| s.strip.empty? }
      config
    end

    def markdown_may_apply?(content)
      content.include?('\\:')
    end

    def on_handle_markdown(content)
      content.gsub(ESCAPED) do |escaped|
        name = Regexp.last_match(1)
        Emoji.find_by_alias(name).nil? ? escaped : ":#{ESCAPE_MARK}#{name}:"
      end
    end

    def html_may_apply?(html)
      html.match?(EMOJI_PATTERN) || Processor.entity_encoded?(html)
    end

    def on_handle_html_document(doc)
      emoji_filter(doc) do |emoji|
        result = emoji_html(emoji)
        # mark current file has been handled
        self.handled = true unless result.nil?
        result
      end
    end

    # Feed readers often block remote images and drop styles: emoji
    # images become their character, or their shortcode
    def on_handle_feed(body, _url)
      name = css_class.split.first
      return if name.nil?

      body.css('img').each do |img|
        next unless img.classes.include?(name)

        alt = img['alt'].to_s
        img.replace(img.document.create_text_node(alt)) unless alt.empty?
      end
    end

    private

    def css_class
      css = config['css']
      (css.is_a?(Hash) ? css['class'] : nil).to_s
    end

    def emoji_html(emoji)
      src = image_src(emoji)
      if emoji.raw && (config['format'] == 'unicode' || src.nil?)
        unicode_html(emoji)
      elsif src
        image_html(emoji, src)
      end
    end

    def unicode_html(emoji)
      "<span class=\"#{h css_class}\" role=\"img\" aria-label=\"#{h label(emoji)}\">#{h emoji.raw}</span>"
    end

    def image_html(emoji, src)
      "<img class=\"#{h css_class}\" src=\"#{h src}\" alt=\"#{h(emoji.raw || ":#{emoji.name}:")}\"" \
        " title=\":#{h emoji.name}:\" width=\"20\" height=\"20\" loading=\"lazy\" decoding=\"async\"" \
        " style=\"#{IMAGE_STYLE}\">"
    end

    def image_src(emoji)
      base = config['src'].to_s.strip
      base.empty? ? nil : File.join(base, emoji.image_filename)
    end

    # A readable name: the Unicode description, or the first alias
    def label(emoji)
      description = emoji.description.to_s.strip
      description.empty? ? emoji.name.to_s.tr('_', ' ') : description
    end

    def h(text)
      CGI.escapeHTML(text.to_s)
    end

    # Replace emoji markups (e.g. :smile:) in text nodes only, so that
    # attribute values, scripts and excluded nodes are never touched.
    def emoji_filter(doc, &block)
      # in case of a page has no the body node, especially when your
      # page's layout field of front matter is nil or unavailable
      body = Html.body(doc)
      return if body.nil?

      excluded = excluded_text_nodes(body)

      # an emoji markup needs a colon; filtering in Ruby is faster than
      # XPath contains()
      body.xpath('.//text()').each do |node|
        content = node.content
        next unless content.include?(':')

        if excluded.include?(node.pointer_id) || node.ancestors.any? { |a| SKIPPED_TAGS.include?(a.name) }
          unescape_skipped(node, content)
          next
        end

        html = replace_emoji_text(content, &block)
        next if html.nil?

        node.replace(Html.fragment_for(node, html))
      end
      unescape_attributes(body)
    end

    # The backslash of an escaped shortcode in code, which Kramdown keeps
    def unescape_skipped(node, content)
      return unless content.include?(ESCAPE_MARK)

      node.content = content.gsub(":#{ESCAPE_MARK}", '\\:')
      self.handled = true
    end

    def unescape_attributes(body)
      body.xpath(".//@*[contains(., '#{ESCAPE_MARK}')]").each do |attr|
        attr.value = attr.value.gsub(":#{ESCAPE_MARK}", ':')
        self.handled = true
      end
    end

    def excluded_text_nodes(body)
      excluded = Set.new
      (SKIPPED_SELECTORS + config['exclude']).each do |selector|
        body.css(selector).each do |node|
          node.xpath('.//text()').each { |t| excluded << t.pointer_id }
        end
      end
      excluded
    end

    # Returns escaped html with emoji replaced, or nil if nothing changed.
    def replace_emoji_text(text)
      math = math_ranges(text)
      html = +''
      last = 0
      pos = 0
      # where a shortcode may start right after another one, :+1::smile:
      chain = nil
      replaced = false

      while (match = EMOJI_PATTERN.match(text, pos))
        start = match.begin(0)
        if match[1]
          # escaped: the shortcode as text
          result = CGI.escapeHTML(":#{match[2]}:")
          self.handled = true
        elsif !starts_shortcode?(text, start, chain) || math.any? { |range| range.cover?(start) }
          pos = start + 1
          next
        else
          emoji = Emoji.find_by_alias(match[2])
          result = emoji.nil? ? nil : yield(emoji)
          if result.nil?
            # reuse the trailing colon, e.g. ":foo:smile:"
            pos = chain = match.end(0) - 1
            next
          end
        end
        html << CGI.escapeHTML(text[last...start]) << result
        last = pos = chain = match.end(0)
        replaced = true
      end

      return nil unless replaced
      html << CGI.escapeHTML(text[last..-1])
    end

    def starts_shortcode?(text, start, chain)
      start.zero? || start == chain || !text[start - 1].match?(WORD_BEFORE)
    end

    def math_ranges(text)
      return [] unless text.include?('$') || text.include?('\\')

      ranges = []
      text.scan(MATH) { ranges << (Regexp.last_match.begin(0)...Regexp.last_match.end(0)) }
      ranges
    end
  end
end
