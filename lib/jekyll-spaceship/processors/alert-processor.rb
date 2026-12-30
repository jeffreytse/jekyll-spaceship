# frozen_string_literal: true

module Jekyll::Spaceship
  # GitHub alerts: a blockquote whose first line is [!NOTE], [!TIP],
  # [!IMPORTANT], [!WARNING] or [!CAUTION] becomes an alert, with
  # GitHub's markup, so Markdown written for GitHub reads the same.
  #
  # Obsidian's callout syntax works too: more types and their aliases,
  # a title after the marker ([!TIP] Use the cache) and folding with
  # [!TYPE]- (folded) or [!TYPE]+ (open), rendered as <details>.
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
          'caution' => 'Caution',
          'abstract' => 'Abstract',
          'info' => 'Info',
          'todo' => 'Todo',
          'success' => 'Success',
          'question' => 'Question',
          'failure' => 'Failure',
          'danger' => 'Danger',
          'bug' => 'Bug',
          'example' => 'Example',
          'quote' => 'Quote'
        }
      }
    end

    # Octicons 19.44.0 (MIT, github.com/primer/octicons), 16px: info,
    # light-bulb, report, alert and stop for GitHub's types, then note,
    # info, tasklist, check-circle, question, x, zap, bug, list-unordered
    # and quote for the callout types
    ICONS = {
      'note' => ['info', 'M0 8a8 8 0 1 1 16 0A8 8 0 0 1 0 8Zm8-6.5a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13ZM6.5 7.75A.75.75 0 0 1 7.25 7h1a.75.75 0 0 1 .75.75v2.75h.25a.75.75 0 0 1 0 1.5h-2a.75.75 0 0 1 0-1.5h.25v-2h-.25a.75.75 0 0 1-.75-.75ZM8 6a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z'],
      'tip' => ['light-bulb', 'M8 1.5c-2.363 0-4 1.69-4 3.75 0 .984.424 1.625.984 2.304l.214.253c.223.264.47.556.673.848.284.411.537.896.621 1.49a.75.75 0 0 1-1.484.211c-.04-.282-.163-.547-.37-.847a8.456 8.456 0 0 0-.542-.68c-.084-.1-.173-.205-.268-.32C3.201 7.75 2.5 6.766 2.5 5.25 2.5 2.31 4.863 0 8 0s5.5 2.31 5.5 5.25c0 1.516-.701 2.5-1.328 3.259-.095.115-.184.22-.268.319-.207.245-.383.453-.541.681-.208.3-.33.565-.37.847a.751.751 0 0 1-1.485-.212c.084-.593.337-1.078.621-1.489.203-.292.45-.584.673-.848.075-.088.147-.173.213-.253.561-.679.985-1.32.985-2.304 0-2.06-1.637-3.75-4-3.75ZM5.75 12h4.5a.75.75 0 0 1 0 1.5h-4.5a.75.75 0 0 1 0-1.5ZM6 15.25a.75.75 0 0 1 .75-.75h2.5a.75.75 0 0 1 0 1.5h-2.5a.75.75 0 0 1-.75-.75Z'],
      'important' => ['report', 'M0 1.75C0 .784.784 0 1.75 0h12.5C15.216 0 16 .784 16 1.75v9.5A1.75 1.75 0 0 1 14.25 13H8.06l-2.573 2.573A1.458 1.458 0 0 1 3 14.543V13H1.75A1.75 1.75 0 0 1 0 11.25Zm1.75-.25a.25.25 0 0 0-.25.25v9.5c0 .138.112.25.25.25h2a.75.75 0 0 1 .75.75v2.19l2.72-2.72a.749.749 0 0 1 .53-.22h6.5a.25.25 0 0 0 .25-.25v-9.5a.25.25 0 0 0-.25-.25Zm7 2.25v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 9a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z'],
      'warning' => ['alert', 'M6.457 1.047c.659-1.234 2.427-1.234 3.086 0l6.082 11.378A1.75 1.75 0 0 1 14.082 15H1.918a1.75 1.75 0 0 1-1.543-2.575Zm1.763.707a.25.25 0 0 0-.44 0L1.698 13.132a.25.25 0 0 0 .22.368h12.164a.25.25 0 0 0 .22-.368Zm.53 3.996v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 11a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z'],
      'caution' => ['stop', 'M4.47.22A.749.749 0 0 1 5 0h6c.199 0 .389.079.53.22l4.25 4.25c.141.14.22.331.22.53v6a.749.749 0 0 1-.22.53l-4.25 4.25A.749.749 0 0 1 11 16H5a.749.749 0 0 1-.53-.22L.22 11.53A.749.749 0 0 1 0 11V5c0-.199.079-.389.22-.53Zm.84 1.28L1.5 5.31v5.38l3.81 3.81h5.38l3.81-3.81V5.31L10.69 1.5ZM8 4a.75.75 0 0 1 .75.75v3.5a.75.75 0 0 1-1.5 0v-3.5A.75.75 0 0 1 8 4Zm0 8a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z'],
      'abstract' => ['note', 'M0 3.75C0 2.784.784 2 1.75 2h12.5c.966 0 1.75.784 1.75 1.75v8.5A1.75 1.75 0 0 1 14.25 14H1.75A1.75 1.75 0 0 1 0 12.25Zm1.75-.25a.25.25 0 0 0-.25.25v8.5c0 .138.112.25.25.25h12.5a.25.25 0 0 0 .25-.25v-8.5a.25.25 0 0 0-.25-.25ZM3.5 6.25a.75.75 0 0 1 .75-.75h7a.75.75 0 0 1 0 1.5h-7a.75.75 0 0 1-.75-.75Zm.75 2.25h4a.75.75 0 0 1 0 1.5h-4a.75.75 0 0 1 0-1.5Z'],
      'info' => ['info', 'M0 8a8 8 0 1 1 16 0A8 8 0 0 1 0 8Zm8-6.5a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13ZM6.5 7.75A.75.75 0 0 1 7.25 7h1a.75.75 0 0 1 .75.75v2.75h.25a.75.75 0 0 1 0 1.5h-2a.75.75 0 0 1 0-1.5h.25v-2h-.25a.75.75 0 0 1-.75-.75ZM8 6a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z'],
      'todo' => ['tasklist', 'M2 2h4a1 1 0 0 1 1 1v4a1 1 0 0 1-1 1H2a1 1 0 0 1-1-1V3a1 1 0 0 1 1-1Zm4.655 8.595a.75.75 0 0 1 0 1.06L4.03 14.28a.75.75 0 0 1-1.06 0l-1.5-1.5a.749.749 0 0 1 .326-1.275.749.749 0 0 1 .734.215l.97.97 2.095-2.095a.75.75 0 0 1 1.06 0ZM9.75 2.5h5.5a.75.75 0 0 1 0 1.5h-5.5a.75.75 0 0 1 0-1.5Zm0 5h5.5a.75.75 0 0 1 0 1.5h-5.5a.75.75 0 0 1 0-1.5Zm0 5h5.5a.75.75 0 0 1 0 1.5h-5.5a.75.75 0 0 1 0-1.5Zm-7.25-9v3h3v-3Z'],
      'success' => ['check-circle', 'M0 8a8 8 0 1 1 16 0A8 8 0 0 1 0 8Zm1.5 0a6.5 6.5 0 1 0 13 0 6.5 6.5 0 0 0-13 0Zm10.28-1.72-4.5 4.5a.75.75 0 0 1-1.06 0l-2-2a.751.751 0 0 1 .018-1.042.751.751 0 0 1 1.042-.018l1.47 1.47 3.97-3.97a.751.751 0 0 1 1.042.018.751.751 0 0 1 .018 1.042Z'],
      'question' => ['question', 'M0 8a8 8 0 1 1 16 0A8 8 0 0 1 0 8Zm8-6.5a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13ZM6.92 6.085h.001a.749.749 0 1 1-1.342-.67c.169-.339.436-.701.849-.977C6.845 4.16 7.369 4 8 4a2.756 2.756 0 0 1 1.637.525c.503.377.863.965.863 1.725 0 .448-.115.83-.329 1.15-.205.307-.47.513-.692.662-.109.072-.22.138-.313.195l-.006.004a6.24 6.24 0 0 0-.26.16.952.952 0 0 0-.276.245.75.75 0 0 1-1.248-.832c.184-.264.42-.489.692-.661.103-.067.207-.132.313-.195l.007-.004c.1-.061.182-.11.258-.161a.969.969 0 0 0 .277-.245C8.96 6.514 9 6.427 9 6.25a.612.612 0 0 0-.262-.525A1.27 1.27 0 0 0 8 5.5c-.369 0-.595.09-.74.187a1.01 1.01 0 0 0-.34.398ZM9 11a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z'],
      'failure' => ['x', 'M3.72 3.72a.75.75 0 0 1 1.06 0L8 6.94l3.22-3.22a.749.749 0 0 1 1.275.326.749.749 0 0 1-.215.734L9.06 8l3.22 3.22a.749.749 0 0 1-.326 1.275.749.749 0 0 1-.734-.215L8 9.06l-3.22 3.22a.751.751 0 0 1-1.042-.018.751.751 0 0 1-.018-1.042L6.94 8 3.72 4.78a.75.75 0 0 1 0-1.06Z'],
      'danger' => ['zap', 'M9.504.43a1.516 1.516 0 0 1 2.437 1.713L10.415 5.5h2.123c1.57 0 2.346 1.909 1.22 3.004l-7.34 7.142a1.249 1.249 0 0 1-.871.354h-.302a1.25 1.25 0 0 1-1.157-1.723L5.633 10.5H3.462c-1.57 0-2.346-1.909-1.22-3.004L9.503.429Zm1.047 1.074L3.286 8.571A.25.25 0 0 0 3.462 9H6.75a.75.75 0 0 1 .694 1.034l-1.713 4.188 6.982-6.793A.25.25 0 0 0 12.538 7H9.25a.75.75 0 0 1-.683-1.06l2.008-4.418.003-.006a.036.036 0 0 0-.004-.009l-.006-.006-.008-.001c-.003 0-.006.002-.009.004Z'],
      'bug' => ['bug', 'M4.72.22a.75.75 0 0 1 1.06 0l1 .999a3.488 3.488 0 0 1 2.441 0l.999-1a.748.748 0 0 1 1.265.332.75.75 0 0 1-.205.729l-.775.776c.616.63.995 1.493.995 2.444v.327c0 .1-.009.197-.025.292.408.14.764.392 1.029.722l1.968-.787a.75.75 0 0 1 .556 1.392L13 7.258V9h2.25a.75.75 0 0 1 0 1.5H13v.5c0 .409-.049.806-.141 1.186l2.17.868a.75.75 0 0 1-.557 1.392l-2.184-.873A4.997 4.997 0 0 1 8 16a4.997 4.997 0 0 1-4.288-2.427l-2.183.873a.75.75 0 0 1-.558-1.392l2.17-.868A5.036 5.036 0 0 1 3 11v-.5H.75a.75.75 0 0 1 0-1.5H3V7.258L.971 6.446a.75.75 0 0 1 .558-1.392l1.967.787c.265-.33.62-.583 1.03-.722a1.677 1.677 0 0 1-.026-.292V4.5c0-.951.38-1.814.995-2.444L4.72 1.28a.75.75 0 0 1 0-1.06Zm.53 6.28a.75.75 0 0 0-.75.75V11a3.5 3.5 0 1 0 7 0V7.25a.75.75 0 0 0-.75-.75ZM6.173 5h3.654A.172.172 0 0 0 10 4.827V4.5a2 2 0 1 0-4 0v.327c0 .096.077.173.173.173Z'],
      'example' => ['list-unordered', 'M5.75 2.5h8.5a.75.75 0 0 1 0 1.5h-8.5a.75.75 0 0 1 0-1.5Zm0 5h8.5a.75.75 0 0 1 0 1.5h-8.5a.75.75 0 0 1 0-1.5Zm0 5h8.5a.75.75 0 0 1 0 1.5h-8.5a.75.75 0 0 1 0-1.5ZM2 14a1 1 0 1 1 0-2 1 1 0 0 1 0 2Zm1-6a1 1 0 1 1-2 0 1 1 0 0 1 2 0ZM2 4a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z'],
      'quote' => ['quote', 'M1.75 2.5h10.5a.75.75 0 0 1 0 1.5H1.75a.75.75 0 0 1 0-1.5Zm4 5h8.5a.75.75 0 0 1 0 1.5h-8.5a.75.75 0 0 1 0-1.5Zm0 5h8.5a.75.75 0 0 1 0 1.5h-8.5a.75.75 0 0 1 0-1.5ZM2.5 7.75v6a.75.75 0 0 1-1.5 0v-6a.75.75 0 0 1 1.5 0Z']
    }.freeze

    # Obsidian's aliases, each to the type it stands for
    ALIASES = {
      'summary' => 'abstract', 'tldr' => 'abstract',
      'hint' => 'tip',
      'check' => 'success', 'done' => 'success',
      'help' => 'question', 'faq' => 'question',
      'attention' => 'warning',
      'fail' => 'failure', 'missing' => 'failure',
      'error' => 'danger',
      'cite' => 'quote'
    }.freeze

    # the marker at the start of the quote's first paragraph: [!TYPE],
    # then - (folded) or + (open) for a foldable alert, then the title
    # up to the end of the line
    MARKER = /\A[ \t]*\[!([a-z]+)\]([+-]?)(?=\s|\z)/i

    # GitHub's colours, light and dark; callout types reuse them, with
    # Primer's cyan, orange and grey for abstract, question and quote
    COLORS = {
      'note' => ['#0969da', '#4493f8'],
      'tip' => ['#1a7f37', '#3fb950'],
      'important' => ['#8250df', '#ab7df8'],
      'warning' => ['#9a6700', '#d29922'],
      'caution' => ['#cf222e', '#f85149'],
      'abstract' => ['#1b7c83', '#39c5cf'],
      'info' => ['#0969da', '#4493f8'],
      'todo' => ['#0969da', '#4493f8'],
      'success' => ['#1a7f37', '#3fb950'],
      'question' => ['#bc4c00', '#db6d28'],
      'failure' => ['#cf222e', '#f85149'],
      'danger' => ['#cf222e', '#f85149'],
      'bug' => ['#cf222e', '#f85149'],
      'example' => ['#8250df', '#ab7df8'],
      'quote' => ['#59636e', '#9198a1']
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

    # A quote with its title in bold, without the icon, for feed readers
    def on_handle_feed(body, _url)
      doc = body.document
      body.css('div, details').each do |alert|
        next unless alert?(alert)

        quote = doc.create_element('blockquote')
        title = alert.at_css("> .#{prefix}-title")
        if title
          span = title.at_css('> span')
          strong = doc.create_element('strong')
          span ? strong.add_child(span.children) : strong.content = title.text.strip
          quote.add_child(doc.create_element('p')).add_child(strong)
          title.remove
        end
        quote.add_child(alert.children)
        alert.replace(quote)
      end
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
      type = match && type_of(match[1])
      return if type.nil?

      fold = match[2]
      rest = text.content[match.end(0)..]
      # nothing after the marker: a quote, as on GitHub
      return if fold.empty? && rest.strip.empty? && first.children.size == 1 &&
                quote.element_children.size == 1

      text.content = rest
      quote.replace(build_alert(quote, type, take_title(first), fold))
      self.handled = true
    end

    def type_of(name)
      name = name.downcase
      name = ALIASES.fetch(name, name)
      name if ICONS.key?(name)
    end

    # Unlinks the title, the rest of the marker's line, from the start of
    # the paragraph, and drops the paragraph when nothing else is left.
    def take_title(paragraph)
      title = []
      paragraph.children.each do |node|
        break end_title_at_break(node) if node.name == 'br'

        if node.text? && node.content.include?("\n")
          head, tail = node.content.split("\n", 2)
          title << paragraph.document.create_text_node(head)
          node.content = tail
          break
        end
        title << node.unlink
      end
      paragraph.remove if paragraph.children.all? { |node| node.text? && node.content.strip.empty? }
      trim(title)
    end

    def end_title_at_break(node)
      after = node.next_sibling
      node.remove
      after.content = after.content.sub(/\A\n/, '') if after&.text?
    end

    # the title without the spaces around it; empty when it has no text
    def trim(title)
      title.first.content = title.first.content.lstrip if title.first&.text?
      title.last.content = title.last.content.rstrip if title.last&.text?
      title.reject! { |node| node.text? && node.content.empty? }
      title
    end

    def build_alert(quote, type, title_nodes, fold)
      alert = quote.document.create_element(fold.empty? ? 'div' : 'details')
      alert['id'] = quote['id'] if quote['id']
      alert['class'] = ([prefix, "#{prefix}-#{type}"] + quote['class'].to_s.split).join(' ')
      alert['open'] = '' if fold == '+'
      alert.add_child(title(quote.document, type, fold.empty? ? 'p' : 'summary', title_nodes))
      quote.children.each { |child| alert.add_child(child) }
      alert
    end

    # The icon and the default title, or the custom title in a <span>, so
    # its inline elements and spaces stay one item of the title's flexbox
    def title(doc, type, tag, nodes)
      name, path = ICONS[type]
      text = nodes.empty? ? (config['titles'] || {})[type] || type.capitalize : ''
      element = Html.fragment_for(
        doc.root || doc,
        "<#{tag} class=\"#{h prefix}-title\"><svg class=\"octicon octicon-#{name}\" viewBox=\"0 0 16 16\" " \
        "width=\"16\" height=\"16\" aria-hidden=\"true\"><path d=\"#{path}\"></path></svg>" \
        "#{h text}</#{tag}>"
      ).children.first
      unless nodes.empty?
        span = element.add_child(doc.create_element('span'))
        nodes.each { |node| span.add_child(node) }
      end
      element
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
        "summary.#{p}-title{cursor:pointer;list-style:none}" \
        "summary.#{p}-title::-webkit-details-marker{display:none}" \
        "summary.#{p}-title::after{content:\"\";width:.4em;height:.4em;" \
        "border:solid currentColor;border-width:0 2px 2px 0;transform:rotate(-45deg)}" \
        ".#{p}[open]>summary.#{p}-title::after{transform:rotate(45deg)}" \
        ".#{p}[open]>summary.#{p}-title:not(:last-child){margin-bottom:1em}" \
        "#{light}@media (prefers-color-scheme:dark){#{dark}}"
    end
  end
end
