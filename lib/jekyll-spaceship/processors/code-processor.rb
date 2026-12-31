# frozen_string_literal: true

require 'cgi'
require 'kramdown'
begin
  require 'kramdown-parser-gfm'
rescue LoadError
  nil
end

module Jekyll::Spaceship
  # Code block titles: a fence like ```yaml title="_config.yml" gets a
  # title bar above the code, as in MkDocs and Docusaurus.
  #
  # Kramdown reads a fence only when its info string is one word, so the
  # markdown stage takes the title out of each fence line Kramdown reads as
  # a fence and hands it on as an attribute list after the block. Once the
  # page is converted, the block is wrapped with the title, so the page's
  # content (in feeds, jsonify...) has it; the html stage adds the styles.
  class CodeProcessor < Processor
    # the fence lines must be seen, which the code exclusion would hide
    exclude :none

    # Before the diagram processors (mermaid!, plantuml!), which read the
    # whole fence line
    priority 25

    def self.config
      {
        # add the default styles to pages with titled code blocks
        'css' => true,
        # class of the title bar, a figcaption in a figure.code-block
        'class' => 'code-title'
      }
    end

    DEFAULT_CLASS = 'code-title'
    CLASS_NAME = /\A[A-Za-z_-][\w-]*\z/.freeze

    def self.normalize_config(config)
      name = config['class']
      unless name.is_a?(String) && name.match?(CLASS_NAME)
        Logger.new(class_name).warn("class #{name.to_s.inspect} is not a valid class name; using #{DEFAULT_CLASS}")
        config['class'] = DEFAULT_CLASS
      end
      config
    end

    WRAPPER_CLASS = 'code-block'

    # set by the markdown stage on the code block, read once converted
    ATTRIBUTE = 'data-spaceship-code-title'
    # the attribute list, should Kramdown ever leave it as text
    LEFTOVER = /\{:[ \t]*#{ATTRIBUTE}="[^"]*"[ \t]*\}/.freeze

    # blockquote markers, indentation, the fence and its info string
    FENCE = /\A(?<quote>(?:[ ]{0,3}>[ ]?)*)(?<indent>[ \t]*)(?<fence>`{3,}|~{3,})(?<info>.*)\z/.freeze
    TITLE = /(?:\A|[ \t])title=(?:"([^"]*)"|'([^']*)')/.freeze

    # Kramdown options that decide what is a fence
    KRAMDOWN_OPTIONS = %w[input parse_block_html gfm_quirks].freeze

    def markdown_may_apply?(content)
      content.include?('title=')
    end

    def html_may_apply?(html)
      html.include?(ATTRIBUTE) || html.include?(%(<figure class="#{WRAPPER_CLASS}">))
    end

    def on_handle_markdown(content)
      lines = content.lines
      edits = {}
      lines.each_with_index do |line, index|
        edit = fence_edit(line)
        edits[index] = edit if edit
      end
      return content if edits.empty?

      blocks = fenced_blocks(lines, edits)
      edits.keys.reverse_each do |open|
        close = blocks[open]
        next if close.nil?

        edit = edits[open]
        lines[open] = edit[:line]
        title = edit[:title]
        next if title.nil?

        if diagram?(edit[:lang])
          logger.warn "#{describe_page}title is not supported on diagram fences: \"#{title}\" left out"
          next
        end
        lines.insert(close + 1, attribute_list(lines[close], title))
      end
      lines.join
    end

    # The converted content of a page, before its layout: what feeds and
    # jsonify read as its content
    def handle_converted(page, output)
      @page = page
      return output unless output.include?(ATTRIBUTE) && process?

      fragment = Html.fragment(output)
      return output unless build_titles(fragment)

      Html.serialize(fragment)
    end

    def on_handle_html_document(doc)
      root = Html.body(doc) || doc
      self.handled = true if build_titles(root)
      return if config['css'] == false || root.at(titled).nil?

      self.handled = true if add_css(doc)
    end

    # The title bar is styled on the page: a bold line in a feed reader
    def on_handle_feed(body, _url)
      body.css(titled).each do |bar|
        paragraph = body.document.create_element('p')
        paragraph.add_child(body.document.create_element('strong', bar.text))
        bar.replace(paragraph)
      end
    end

    private

    def titled
      "figure.#{WRAPPER_CLASS} > figcaption.#{prefix}"
    end

    # Wrap the blocks the markdown stage marked, and remove any marker
    # left as text; whether anything changed
    def build_titles(root)
      changed = false
      root.css("[#{ATTRIBUTE}]").each do |node|
        title = CGI.unescape(node[ATTRIBUTE])
        node.remove_attribute(ATTRIBUTE)
        wrap(node, title)
        changed = true
      end
      root.xpath('.//text()').each do |text|
        next unless text.content.match?(LEFTOVER)
        next if text.ancestors.any? { |node| %w[code pre].include?(node.name) }

        changed = true
        remove_leftover(text)
      end
      changed
    end

    def remove_leftover(text)
      parent = text.parent
      text.content = text.content.gsub(LEFTOVER, '')
      return unless text.content.strip.empty?

      text.remove
      parent.remove if parent&.name == 'p' && parent.children.all? { |c| c.text? && c.content.strip.empty? }
    end

    # The fence line without its title, or nil when the line isn't one to
    # change: only a fence whose info string is one word without the title
    # is read as a fence by Kramdown. title: nil for an empty title.
    def fence_edit(line)
      ending = line[/\r?\n\z/].to_s
      text = line.chomp
      match = FENCE.match(text)
      return if match.nil?

      info = match[:info]
      title = TITLE.match(info)
      return if title.nil?
      # a backtick fence can't have a backtick in its info string
      return if match[:fence].start_with?('`') && info.include?('`')

      rest = info.sub(TITLE, '').rstrip
      words = rest.split
      return if words.size > 1 || TITLE.match?(rest)

      value = title[1] || title[2]
      head = text[0...match.begin(:info)]
      {
        line: "#{head}#{rest}#{ending}",
        # one word, so the line opens a fence where it did before
        trial: "#{head}#{words.first || 'spaceship'}#{ending}",
        lang: words.first,
        title: value.strip.empty? ? nil : value
      }
    end

    # {opening line => closing line} of the fenced code blocks Kramdown
    # reads, with the edited fence lines
    def fenced_blocks(lines, edits)
      trial = lines.each_with_index.map { |line, index| edits[index] ? edits[index][:trial] : line }
      blocks = {}
      each_fenced_block(kramdown_root(trial.join)) do |element|
        open = element.options[:location] - 1
        close = open + element.value.count("\n") + 1
        match = FENCE.match(lines[close].to_s.chomp)
        blocks[open] = close if match && match[:info].strip.empty?
      end
      blocks
    end

    def each_fenced_block(element, &block)
      yield element if element.type == :codeblock && element.options[:fenced] && element.options[:location]
      element.children.each { |child| each_fenced_block(child, &block) }
    end

    def kramdown_root(text)
      Kramdown::Document.new(text, kramdown_options).root
    end

    def kramdown_options
      site = @page.respond_to?(:site) ? @page.site : nil
      config = site.respond_to?(:config) ? site.config['kramdown'] : nil
      options = { input: 'GFM' }
      (config.is_a?(Hash) ? config : {}).each do |key, value|
        options[key.to_sym] = value if KRAMDOWN_OPTIONS.include?(key.to_s) && !value.nil?
      end
      options[:input] = 'kramdown' if options[:input].to_s == 'GFM' && !defined?(Kramdown::Parser::GFM)
      options
    end

    # The language of a fence a diagram processor renders on the page
    def diagram?(lang)
      return false if lang.nil?

      Manager.processors.any? do |processor|
        syntax = processor.config.is_a?(Hash) ? processor.config['syntax'] : nil
        syntax.is_a?(Hash) && syntax['code'].to_s == lang && Manager.page_uses?(@page, processor)
      end
    end

    def describe_page
      path = @page.respond_to?(:relative_path) ? @page.relative_path : nil
      path ? "#{path}: " : ''
    end

    # An attribute list for the block, indented as its closing fence; the
    # title is url-encoded so no Markdown or Liquid in it is read
    def attribute_list(close, title)
      ending = close[/\r?\n\z/]
      prefix = close[/\A(?:[ ]{0,3}>[ ]?)*[ \t]*/]
      list = "#{prefix}{: #{ATTRIBUTE}=\"#{CGI.escape(title)}\"}"
      ending ? "#{list}#{ending}" : "\n#{list}"
    end

    def wrap(node, title)
      doc = node.document
      figure = doc.create_element('figure', 'class' => WRAPPER_CLASS)
      caption = doc.create_element('figcaption', 'class' => prefix)
      add_title(caption, title)
      node.add_previous_sibling(figure)
      figure.add_child(caption)
      figure.add_child(node)
    end

    # The title as text; an empty comment between two = keeps a highlight
    # (==text==) from being read in it, as an escaped == in Markdown
    def add_title(caption, title)
      title.split(/(?<==)(?==)/).each_with_index do |part, index|
        caption.add_child(caption.document.create_comment('')) if index.positive?
        caption.add_child(caption.document.create_text_node(part))
      end
    end

    def prefix
      config['class']
    end

    # Before the site's own styles, so they can override these
    def add_css(doc)
      head = doc.at('head')
      return if head.nil? || head.at("style[data-spaceship='code']")

      style = doc.create_element('style', css)
      style['data-spaceship'] = 'code'
      first = head.at('link[rel~="stylesheet"], style')
      first ? first.add_previous_sibling(style) : head.add_child(style)
    end

    def css
      w = ".#{WRAPPER_CLASS}"
      t = "#{w}>.#{prefix}"
      "#{w}{margin:0 0 1rem}" \
        "#{t}{padding:.375rem 1rem;font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;" \
        "font-size:85%;line-height:1.5;color:#1f2328;background:#f6f8fa;" \
        "border:1px solid #d1d9e0;border-bottom:0;border-radius:6px 6px 0 0}" \
        "#{t}+*,#{t}+* pre{margin-top:0;border-top-left-radius:0;border-top-right-radius:0}" \
        "#{w}>:last-child{margin-bottom:0}" \
        "@media (prefers-color-scheme:dark){#{t}{color:#f0f6fc;background:#151b23;border-color:#3d444d}}"
    end
  end
end
