# frozen_string_literal: true

module Jekyll::Spaceship
  # GitHub alerts: a blockquote whose first line is [!NOTE], [!TIP],
  # [!IMPORTANT], [!WARNING] or [!CAUTION] becomes an alert, with
  # GitHub's markup, so Markdown written for GitHub reads the same.
  class AlertProcessor < Processor
    def self.config
      {
        # add the default styles to pages with alerts
        'css' => true,
        # class of the alert; types and the title add -note, -title, ...
        'class' => 'markdown-alert',
        'titles' => {
          'note' => 'Note',
          'tip' => 'Tip',
          'important' => 'Important',
          'warning' => 'Warning',
          'caution' => 'Caution'
        }
      }
    end

    # Octicons (MIT, github.com/primer/octicons): info, light-bulb, report,
    # alert and stop, 16px
    ICONS = {
      'note' => ['info', 'M0 8a8 8 0 1 1 16 0A8 8 0 0 1 0 8Zm8-6.5a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13ZM6.5 7.75A.75.75 0 0 1 7.25 7h1a.75.75 0 0 1 .75.75v2.75h.25a.75.75 0 0 1 0 1.5h-2a.75.75 0 0 1 0-1.5h.25v-2h-.25a.75.75 0 0 1-.75-.75ZM8 6a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z'],
      'tip' => ['light-bulb', 'M8 1.5c-2.363 0-4 1.69-4 3.75 0 .984.424 1.625.984 2.304l.214.253c.223.264.47.556.673.848.284.411.537.896.621 1.49a.75.75 0 0 1-1.484.211c-.04-.282-.163-.547-.37-.847a8.456 8.456 0 0 0-.542-.68c-.084-.1-.173-.205-.268-.32C3.201 7.75 2.5 6.766 2.5 5.25 2.5 2.31 4.863 0 8 0s5.5 2.31 5.5 5.25c0 1.516-.701 2.5-1.328 3.259-.095.115-.184.22-.268.319-.207.245-.383.453-.541.681-.208.3-.33.565-.37.847a.751.751 0 0 1-1.485-.212c.084-.593.337-1.078.621-1.489.203-.292.45-.584.673-.848.075-.088.147-.173.213-.253.561-.679.985-1.32.985-2.304 0-2.06-1.637-3.75-4-3.75ZM5.75 12h4.5a.75.75 0 0 1 0 1.5h-4.5a.75.75 0 0 1 0-1.5ZM6 15.25a.75.75 0 0 1 .75-.75h2.5a.75.75 0 0 1 0 1.5h-2.5a.75.75 0 0 1-.75-.75Z'],
      'important' => ['report', 'M0 1.75C0 .784.784 0 1.75 0h12.5C15.216 0 16 .784 16 1.75v9.5A1.75 1.75 0 0 1 14.25 13H8.06l-2.573 2.573A1.458 1.458 0 0 1 3 14.543V13H1.75A1.75 1.75 0 0 1 0 11.25Zm1.75-.25a.25.25 0 0 0-.25.25v9.5c0 .138.112.25.25.25h2a.75.75 0 0 1 .75.75v2.19l2.72-2.72a.749.749 0 0 1 .53-.22h6.5a.25.25 0 0 0 .25-.25v-9.5a.25.25 0 0 0-.25-.25Zm7 2.25v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 9a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z'],
      'warning' => ['alert', 'M6.457 1.047c.659-1.234 2.427-1.234 3.086 0l6.082 11.378A1.75 1.75 0 0 1 14.082 15H1.918a1.75 1.75 0 0 1-1.543-2.575Zm1.763.707a.25.25 0 0 0-.44 0L1.698 13.132a.25.25 0 0 0 .22.368h12.164a.25.25 0 0 0 .22-.368Zm.53 3.996v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 11a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z'],
      'caution' => ['stop', 'M4.47.22A.749.749 0 0 1 5 0h6c.199 0 .389.079.53.22l4.25 4.25c.141.14.22.331.22.53v6a.749.749 0 0 1-.22.53l-4.25 4.25A.749.749 0 0 1 11 16H5a.749.749 0 0 1-.53-.22L.22 11.53A.749.749 0 0 1 0 11V5c0-.199.079-.389.22-.53Zm.84 1.28L1.5 5.31v5.38l3.81 3.81h5.38l3.81-3.81V5.31L10.69 1.5ZM8 4a.75.75 0 0 1 .75.75v3.5a.75.75 0 0 1-1.5 0v-3.5A.75.75 0 0 1 8 4Zm0 8a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z']
    }.freeze

    # the marker alone on the first line of the quote's first paragraph
    MARKER = /\A[ \t]*\[!(note|tip|important|warning|caution)\][ \t]*(?:\n|\z)/i

    # GitHub's colours, light and dark
    COLORS = {
      'note' => ['#0969da', '#4493f8'],
      'tip' => ['#1a7f37', '#3fb950'],
      'important' => ['#8250df', '#ab7df8'],
      'warning' => ['#9a6700', '#d29922'],
      'caution' => ['#cf222e', '#f85149']
    }.freeze

    def html_may_apply?(html)
      html.include?('[!')
    end

    def on_handle_html_document(doc)
      root = Html.body(doc) || doc
      root.css('blockquote').each do |quote|
        next if quote.ancestors.any? { |node| %w[pre code].include?(node.name) || alert?(node) }

        handle_quote(quote)
      end
      add_css(doc) if handled && config['css'] != false
    end

    private

    def prefix
      config['class'].to_s.empty? ? 'markdown-alert' : config['class'].to_s
    end

    def alert?(node)
      node.element? && node['class'].to_s.split.include?(prefix)
    end

    def handle_quote(quote)
      first = quote.element_children.first
      return unless first&.name == 'p'

      text = first.children.first
      return unless text&.text?

      match = text.content.match(MARKER)
      return if match.nil?

      rest = text.content[match.end(0)..]
      # nothing after the marker: a quote, as on GitHub
      return if rest.strip.empty? && first.children.size == 1 && quote.element_children.size == 1

      type = match[1].downcase
      if rest.strip.empty? && first.children.size == 1
        first.remove
      else
        text.content = rest
      end
      quote.replace(build_alert(quote, type))
      self.handled = true
    end

    def build_alert(quote, type)
      alert = quote.document.create_element('div')
      alert['id'] = quote['id'] if quote['id']
      alert['class'] = ([prefix, "#{prefix}-#{type}"] + quote['class'].to_s.split).join(' ')
      alert.add_child(title(quote.document, type))
      quote.children.each { |child| alert.add_child(child) }
      alert
    end

    def title(doc, type)
      name, path = ICONS[type]
      text = (config['titles'] || {})[type] || type.capitalize
      Html.fragment_for(
        doc.root || doc,
        "<p class=\"#{h prefix}-title\"><svg class=\"octicon octicon-#{name}\" viewBox=\"0 0 16 16\" " \
        "width=\"16\" height=\"16\" aria-hidden=\"true\"><path d=\"#{path}\"></path></svg>" \
        "#{h text}</p>"
      ).children.first
    end

    def h(value)
      CGI.escapeHTML(value.to_s)
    end

    # Before the site's own styles, so they can override these
    def add_css(doc)
      head = doc.at('head')
      return if head.nil? || head.at("style[data-spaceship='alert']")

      style = doc.create_element('style', css)
      style['data-spaceship'] = 'alert'
      first = head.at('link[rel~="stylesheet"], style')
      first ? first.add_previous_sibling(style) : head.add_child(style)
    end

    def css
      p = prefix
      light = COLORS.map { |type, (color, _)| ".#{p}-#{type}{--#{p}-color:#{color}}" }.join
      dark = COLORS.map { |type, (_, color)| ".#{p}-#{type}{--#{p}-color:#{color}}" }.join
      ".#{p}{padding:.5rem 1rem;margin-bottom:1rem;color:inherit;" \
        "border-left:.25em solid var(--#{p}-color,#d1d9e0)}" \
        ".#{p}>:first-child{margin-top:0}.#{p}>:last-child{margin-bottom:0}" \
        ".#{p}-title{display:flex;align-items:center;gap:.5rem;font-weight:500;" \
        "line-height:1;color:var(--#{p}-color)}" \
        ".#{p}-title .octicon{fill:currentColor}" \
        "#{light}@media (prefers-color-scheme:dark){#{dark}}"
    end
  end
end
