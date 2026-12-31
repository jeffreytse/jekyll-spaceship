# frozen_string_literal: true

module Jekyll::Spaceship
  # Figure captions: an image with a title, alone in its paragraph (or
  # alone inside a link alone in its paragraph), becomes a figure whose
  # caption is the title, since Kramdown has no image captions.
  class FigureProcessor < Processor
    # After the media processor, whose titled images become embeds, and
    # before the emoji processor, so captions get emoji too
    priority 13

    def self.config
      {
        # class of the figure, before classes set on the paragraph
        'class' => 'figure',
        # keep the title on the image (the caption already shows it)
        'keep_title' => false,
        # add a small stylesheet to pages with figures
        'css' => false
      }
    end

    def html_may_apply?(html)
      html.match?(/<img\b/i) && html.include?('title=')
    end

    def on_handle_html_document(doc)
      root = Html.body(doc) || doc
      root.css('p').each { |paragraph| handle_paragraph(paragraph) }
      add_css(doc) if handled && config['css'] == true
    end

    private

    def css_class
      config['class'].to_s.strip
    end

    def handle_paragraph(paragraph)
      content = only_child(paragraph)
      return if content.nil?

      img = content.name == 'a' ? only_child(content) : content
      return unless img&.name == 'img'

      title = img['title'].to_s.strip
      return if title.empty? || emoji?(img)

      img.remove_attribute('title') unless config['keep_title'] == true
      paragraph.replace(build_figure(paragraph, content, title))
      self.handled = true
    end

    # The single element child of node, when it holds nothing else but
    # whitespace and comments
    def only_child(node)
      children = node.children.reject do |child|
        child.comment? || (child.text? && child.content.strip.empty?)
      end
      return unless children.size == 1 && children.first.element?

      children.first
    end

    # Emoji images written in the page (older versions also marked them
    # with a raw attribute)
    def emoji?(img)
      img.key?('raw') || img['class'].to_s.split.include?('emoji')
    end

    def build_figure(paragraph, content, title)
      doc = paragraph.document
      figure = doc.create_element('figure')
      paragraph.attribute_nodes.each { |attr| figure[attr.name] = attr.value }
      classes = ([css_class] + paragraph['class'].to_s.split).reject(&:empty?).uniq
      classes.empty? ? figure.remove_attribute('class') : figure['class'] = classes.join(' ')
      figure.add_child(content)
      caption = doc.create_element('figcaption')
      caption.content = title
      figure.add_child(caption)
      figure
    end

    # Before the site's own styles, so they can override these
    def add_css(doc)
      head = doc.at('head')
      return if head.nil? || head.at("style[data-spaceship='figure']")

      style = doc.create_element('style', css)
      style['data-spaceship'] = 'figure'
      first = head.at('link[rel~="stylesheet"], style')
      first ? first.add_previous_sibling(style) : head.add_child(style)
    end

    def css
      selector = css_class.empty? ? 'figure' : "figure.#{css_class}"
      "#{selector}{margin:1rem 0;text-align:center}" \
        "#{selector} img{max-width:100%;height:auto}" \
        "#{selector}>figcaption{margin-top:.5rem;font-size:.875em;color:#6e7781}"
    end
  end
end
