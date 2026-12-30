# frozen_string_literal: true

require "nokogiri"

module Jekyll::Spaceship
  class MathjaxProcessor < Processor
    # Math is what this processor handles, so it must not be hidden from it.
    exclude :code, :liquid_filter

    def self.config
      {
        'src' => [
          'https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-mml-chtml.js',
        ],
        'config' => {
          'tex' => {
            'inlineMath' => [['$','$'], ['\\(','\\)']],
            'displayMath' => [['$$','$$'], ['\\[','\\]']]
          },
          'svg' => { 'fontCache' => 'global' }
        },
        'optimize' => {
          'enabled' => true,
          'include' => [],
          'exclude' => []
        }
      }
    end

    # a single src may be given as a string
    def self.normalize_config(config)
      config['src'] = [config['src']] if config['src'].is_a?(String)
      config
    end

    def process?
      return true if Type.html?(output_ext) or Type.markdown?(output_ext)
    end

    def on_handle_markdown(content)
      # pre-handle mathjax expressions in markdown, in one pass so that
      # nothing is escaped twice
      patterns = get_math_patterns()
      content.gsub(markdown_math_pattern(patterns)) do |expr|
        next '\\\\$' if expr == '\\$'

        math_markdown(expr, patterns)
      end
    end

    # \$ outside math is a dollar sign; kramdown would drop its backslash,
    # so it gets another one and MathJax's processEscapes shows a $. Then
    # every expression, in the order of the patterns.
    def markdown_math_pattern(patterns)
      Regexp.union(ESCAPED_DOLLAR, *patterns['include'])
    end

    def math_markdown(expr, patterns)
      return expr unless math_body?(expr, patterns)
      return expr if patterns['exclude'].any? { |pe| expr.match?(pe) }

      # kramdown reads every \\ as an escaped \, so doubling each
      # backslash gives MathJax the expression as written, and no \( or
      # \[ delimiter is taken for an escaped bracket. A backslash ending
      # a line gets a space, or kramdown would take \\ for a line break.
      # $$ is escaped so kramdown leaves display math to MathJax, and _
      # and * so they aren't emphasis; \_ and \* already are escaped.
      expr
        .gsub(/\\(?![_*])/) { '\\\\' }
        .gsub(/\\(?=\r?\n)/) { '\\ ' }
        .gsub(/(?<!\\)\$\$/) { '\\$\\$' }
        .gsub(/(?<!\\)[_*]/) { |c| "\\#{c}" }
    end

    # Whether the expression has a body, by the pattern matching all of it
    def math_body?(expr, patterns)
      patterns['include'].any? do |pattern|
        match = pattern.match(expr)
        match && match[0] == expr && !match[2].to_s.empty?
      end
    end

    def markdown_may_apply?(content)
      math_may_appear?(content)
    end

    # Without optimizing, MathJax is added to every page
    def html_may_apply?(html)
      return true unless config['optimize']['enabled'] == true

      math_may_appear?(html) || Processor.entity_encoded?(html)
    end

    def math_may_appear?(text)
      return true unless config['optimize']['include'].empty?

      math_openers.any? { |opener| text.include?(opener) }
    end

    def on_handle_html_document(doc)
      head = doc.at('head')
      return if head.nil?
      return if not self.has_mathjax_expression? doc

      self.handled = true

      # add mathjax config
      cfg = config['config'].to_json
      head.add_child("<script>MathJax=#{cfg}</script>")

      # add mathjax dependencies
      config['src'].each do |src|
        head.add_child("<script src=\"#{src}\" defer></script>")
      end
    end

    # Feed readers run no MathJax: math stays as its TeX source, and
    # math scripts (Kramdown's older output) become that source
    def on_handle_feed(body, _url)
      body.css('script[type^="math/tex"]').each do |script|
        display = script['type'].include?('mode=display')
        script.replace(body.document.create_text_node(display ? "\\[#{script.content}\\]" : "\\(#{script.content}\\)"))
      end
    end

    def has_mathjax_expression?(doc)
      return true unless config['optimize']['enabled'] == true
      return false unless may_have_mathjax_expression?(doc)
      scan_mathjax_expression(doc) do
        return true
      end
      false
    end

    # Cheap pre-check: an expression needs an opening delimiter somewhere in
    # the body text, unless custom include patterns are configured.
    def may_have_mathjax_expression?(doc)
      return true unless config['optimize']['include'].empty?
      text = doc.css('body').text
      math_openers.any? { |opener| text.include?(opener) }
    end

    def math_openers
      ['tex', 'tex2jax'].flat_map do |t|
        ['inlineMath', 'displayMath'].flat_map do |m|
          (config.dig('config', t, m) || []).map(&:first)
        end
      end
    end

    # Compiled once per config: config is frozen, so this can't go stale
    def get_math_patterns()
      return @math_patterns if @math_patterns_config.equal?(config)

      @math_patterns_config = config
      @math_patterns = build_math_patterns
    end

    def build_math_patterns
      delimiters = ['tex', 'tex2jax'].flat_map do |t|
        ['inlineMath', 'displayMath'].flat_map { |m| config.dig('config', t, m) || [] }
      end
      # the longest opener first, so $$x$$ is taken as display math rather
      # than as two empty $ expressions; not after a lone backslash, which
      # escapes the delimiter
      patterns = delimiters.sort_by { |open, _| -open.size }.map do |open, close|
        btag = Regexp.escape(open)
        etag = Regexp.escape(close)
        /((?<!(?<!\\)\\)#{btag}([\s\S]*?)(?<!(?<!\\)\\)#{etag})/
      end
      config['optimize']['include'].each do |pattern|
        # group 1 is the expression, group 2 its body (here: all of it)
        patterns <<= /((#{pattern}))/
      end
      {
        'include' => patterns.freeze,
        'exclude' => config['optimize']['exclude'].map { |pe| Regexp.new(pe) }.freeze
      }.freeze
    end

    # Elements whose text can't hold an expression for MathJax
    # a dollar sign escaped for MathJax's processEscapes
    ESCAPED_DOLLAR = /(?<!\\)\\\$/
    SKIPPED_ELEMENTS = ['code', 'pre', 'figure'].freeze
    # Children an element may have and still be scanned as one text:
    # inline elements, so a paragraph with bold or italic text counts,
    # but no blocks, whose delimiters mustn't pair across paragraphs
    SCANNED_CHILDREN = %w(
      text br span img svg a
      strong em b i u s del ins mark sub sup small abbr cite q time
    ).freeze

    def scan_mathjax_expression(doc, &block)
      patterns = get_math_patterns()
      body = doc.at('body')
      return if body.nil?

      each_scanned_element(body) do |node|
        children = scanned_children(node)
        # filter invalid nodes
        next if children.empty?
        next unless children.all? { |child| SCANNED_CHILDREN.include?(child.name) }

        text = scanned_text(node)
        patterns['include'].each do |pattern|
          # check normal mathjax expression
          text.scan(pattern) do |result|
            expr = result[0]
            body = result[1]
            next if body.size.zero?
            is_excluded = false
            patterns['exclude'].each do |pe|
              break is_excluded = true if expr.match(pe)
            end
            next if is_excluded
            block.call(node, expr)
          end
        end
      end
    end

    # Yield the body elements that could hold an expression, leaving out
    # code, pre, figure and non-math scripts with everything inside them.
    # An expression starts with the first character of an opening
    # delimiter, so only elements around a text node holding one can
    # match; they are yielded as they are found, so a caller looking for
    # any expression stops early. Custom include patterns have no known
    # delimiter, so every element is yielded.
    def each_scanned_element(body, &block)
      chars = config['optimize']['include'].empty? ? math_openers.map { |o| o[0] }.uniq : []
      return all_scanned_elements(body).each(&block) if chars.empty?

      seen = {}.compare_by_identity
      # filtering in Ruby is faster than XPath contains(), and lets the
      # walk stop at the first expression
      body.xpath('.//text()').each do |text|
        content = text.content
        next unless chars.any? { |c| content.include?(c) }

        ancestors = []
        node = text.parent
        until node.nil? || node.equal?(body)
          break ancestors = nil if skipped_node?(node)
          ancestors << node
          node = node.parent
        end
        ancestors&.each do |element|
          next if seen[element]

          seen[element] = true
          yield element
        end
      end
    end

    # body elements in document order, without the skipped ones
    def all_scanned_elements(body)
      elements = []
      stack = scanned_children(body).reverse
      until stack.empty?
        node = stack.pop
        next unless node.element?

        elements << node
        stack.concat(scanned_children(node).reverse)
      end
      elements
    end

    def skipped_node?(node)
      return false unless node.element?
      return true if SKIPPED_ELEMENTS.include?(node.name)

      node.name == 'script' && !node['type']&.match(/math\/tex/)
    end

    def scanned_children(node)
      node.children.reject { |child| skipped_node?(child) }
    end

    # The node's text without the text of skipped elements
    def scanned_text(node)
      node.children.map do |child|
        if child.text? || child.cdata?
          child.content
        elsif child.element? && !skipped_node?(child)
          scanned_text(child)
        else
          ''
        end
      end.join
    end
  end
end
