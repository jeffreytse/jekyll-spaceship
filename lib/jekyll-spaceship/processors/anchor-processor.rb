# frozen_string_literal: true

require 'set'

module Jekyll::Spaceship
  # Anchor links on headings, as on GitHub: a heading with an id gets a
  # link to itself, shown on hover, so readers can copy a link to a
  # section. Opt-in: add 'anchor-processor' to the jekyll-spaceship
  # processors list.
  class AnchorProcessor < Processor
    # after the processors that change heading content (e.g. emoji), and
    # before the element processor, so its rules can style the links
    priority :low

    def self.config
      {
        # add the default styles to pages with anchors
        'css' => true,
        'class' => 'anchor',
        'symbol' => '#',
        # 'after' or 'before' the heading text
        'position' => 'after',
        # heading levels to link, 1 to 6
        'levels' => [2, 3, 4, 5, 6],
        # CSS selectors: headings matching or inside them are left alone
        'exclude' => []
      }
    end

    def self.normalize_config(config)
      config['levels'] = Array(config['levels']).map { |level| level.to_s.sub(/\Ah/i, '').to_i }
                                                .select { |level| level.between?(1, 6) }.uniq
      config['exclude'] = Array(config['exclude']).map(&:to_s).reject { |s| s.strip.empty? }
      config['position'] = config['position'].to_s == 'before' ? 'before' : 'after'
      config['class'] = config['class'].to_s.split.first || 'anchor'
      config
    end

    HEADING = /<h[1-6]\b[^>]*\sid=/i

    def html_may_apply?(html)
      html.match?(HEADING)
    end

    def on_handle_html_document(doc)
      root = Html.body(doc)
      return if root.nil? || config['levels'].empty?

      selector = config['levels'].map { |level| "h#{level}[id]" }.join(', ')
      excluded = excluded_headings(root, selector)
      root.css(selector).each do |heading|
        next if heading['id'].empty? || excluded.include?(heading.pointer_id) || anchored?(heading)

        add_anchor(heading)
        self.handled = true
      end
      add_css(doc) if handled && config['css'] != false
    end

    # A heading's anchor is a symbol a feed reader shows as text
    def on_handle_feed(body, _url)
      body.css((1..6).map { |level| "h#{level} > a" }.join(', ')).each do |link|
        link.remove if link['class'].to_s.split.include?(config['class'])
      end
    end

    private

    def excluded_headings(root, selector)
      config['exclude'].flat_map do |exclude|
        root.css(exclude).flat_map { |node| [node, *node.css(selector)] }
      end.map(&:pointer_id).to_set
    end

    def anchored?(heading)
      heading.element_children.any? do |child|
        child.name == 'a' && child['class'].to_s.split.include?(config['class'])
      end
    end

    def add_anchor(heading)
      label = text_of(heading).gsub(/[[:space:]]+/, ' ').strip
      link = heading.document.create_element('a', config['symbol'].to_s)
      link['class'] = config['class']
      link['href'] = "##{encode(heading['id'])}"
      link['aria-label'] = "Link to #{label}"
      config['position'] == 'before' ? heading.prepend_child(link) : heading.add_child(link)
    end

    # The heading's text, with images (e.g. emoji) read as their alt text
    def text_of(node)
      return node.text if node.text? || node.cdata?
      return node['alt'].to_s if node.name == 'img'

      node.children.map { |child| text_of(child) }.join
    end

    # Characters allowed in a URL fragment stay; the rest (spaces,
    # non-ASCII, ...) are percent-encoded as UTF-8, which browsers decode
    # to find the element with that id
    def encode(id)
      id.gsub(%r{[^A-Za-z0-9\-._~!$&'()*+,;=:@/?]}) do |char|
        char.bytes.map { |byte| format('%%%02X', byte) }.join
      end
    end

    # Before the site's own styles, so they can override these
    def add_css(doc)
      head = doc.at('head')
      return if head.nil? || head.at("style[data-spaceship='anchor']")

      style = doc.create_element('style', css)
      style['data-spaceship'] = 'anchor'
      first = head.at('link[rel~="stylesheet"], style')
      first ? first.add_previous_sibling(style) : head.add_child(style)
    end

    # Hidden with opacity, not display, so showing it moves nothing, and
    # it can still be focused; visible on devices that cannot hover
    def css
      c = config['class']
      side = config['position'] == 'before' ? 'right' : 'left'
      hover = config['levels'].map { |level| "h#{level}:hover>.#{c}" }.join(',')
      ".#{c}{margin-#{side}:.25em;padding:0 .25em;color:inherit;text-decoration:none;" \
        "opacity:0;transition:opacity .15s}" \
        "#{hover},.#{c}:focus{opacity:1}" \
        ".#{c}:focus-visible{outline:2px solid currentColor;outline-offset:2px}" \
        "@media (hover:none){.#{c}{opacity:1}}"
    end
  end
end
