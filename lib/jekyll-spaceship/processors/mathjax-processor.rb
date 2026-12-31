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
          }
        },
        # how a single $ pairs (MathSpans): by default, the Pandoc rule
        'dollars' => {
          'allow_space' => false,
          'allow_digits' => false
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
      # nothing is escaped twice, and only in text kramdown reads as
      # markdown: code, link destinations and raw html stay as written
      patterns = get_math_patterns()
      warn_spaced_dollars(content)
      text = MarkdownText.new(content, parse_block_html: parse_block_html?, code: @exclusion_store)
      text.escape do |markdown|
        markdown.gsub(markdown_math_pattern(patterns)) do |expr|
          next '\\\\$' if expr == '\\$'

          math_markdown(expr, patterns)
        end
      end
    end

    # $ ... $ with whitespace just inside was math before the Pandoc rule:
    # say so, once per page
    def warn_spaced_dollars(content)
      expr = math_spans.spaced(content, MathSpans::IN_PARAGRAPH)
      return if expr.nil?

      name = page_name
      site = @page.respond_to?(:site) ? @page.site : nil
      time = site.respond_to?(:time) ? site.time : nil
      return unless Logger.once?([:mathjax_dollars, site.object_id, time, name])

      expr = "#{expr[0, 37]}...$" if expr.size > 40
      logger.warn "#{name}: `#{expr}` is not math, as whitespace sits just inside its $: " \
                  'write `$x$`, or set `mathjax.dollars.allow_space: true`'
    end

    def page_name
      %i(relative_path path).each do |name|
        return @page.public_send(name).to_s if @page.respond_to?(name)
      end
      'a page'
    end

    # Whether kramdown parses the content of block html as markdown
    def parse_block_html?
      site = @page.respond_to?(:site) ? @page.site : nil
      config = site.respond_to?(:config) ? site.config : nil
      config.is_a?(Hash) && config.dig('kramdown', 'parse_block_html') == true
    end

    # \$ outside math is a dollar sign; kramdown would drop its backslash,
    # so it gets another one and MathJax's processEscapes shows a $. Then
    # every expression, in the order of the patterns.
    def markdown_math_pattern(patterns)
      Regexp.union(ESCAPED_DOLLAR, *patterns['markdown'])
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
      patterns['markdown'].any? do |pattern|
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
      # a page loading MathJax itself gets no second copy
      return if mathjax_loaded?(doc)

      # the body, or the fragment of a page without layout
      root = Html.body(doc)
      unless self.has_mathjax_expression?(doc, root)
        # no MathJax to show \$ as a dollar sign
        self.handled = true if unescape_dollars(root)
        return
      end
      # without <head>, there is nowhere to add MathJax
      head = doc.at('head')
      return if head.nil?

      self.handled = true

      # add mathjax config; </ can't end the script early
      script = doc.create_element('script')
      script.content = "MathJax=#{config['config'].to_json.gsub('</', '<\/')}"
      head.add_child(script)

      # add mathjax dependencies
      config['src'].each do |src|
        script = doc.create_element('script')
        script['src'] = src
        script['defer'] = ''
        head.add_child(script)
      end
    end

    # MathJax= or window.MathJax=, not MathJax== or x.MathJax=
    MATHJAX_SETTER = /(?:\bwindow\s*\.\s*|(?<![\w$.]))MathJax\s*=(?!=)/.freeze

    # Whether the page loads MathJax, or sets its config, itself
    def mathjax_loaded?(doc)
      doc.css('script').any? do |script|
        src = script['src']
        next src.downcase.include?('mathjax') unless src.nil?

        type = script['type'].to_s
        next false unless type.empty? || type.match?(/javascript|ecmascript|module/i)

        script.content.match?(MATHJAX_SETTER)
      end
    end

    # Feed readers run no MathJax: math stays as its TeX source, and
    # math scripts (Kramdown's older output) become that source; \$
    # outside math becomes the dollar sign MathJax would show
    def on_handle_feed(body, _url)
      body.css('script[type^="math/tex"]').each do |script|
        display = script['type'].include?('mode=display')
        script.replace(body.document.create_text_node(display ? "\\[#{script.content}\\]" : "\\(#{script.content}\\)"))
      end
      unescape_dollars(body)
    end

    # Elements whose text \$ is left in
    UNESCAPED_ELEMENTS = %w(code pre kbd samp script style textarea).freeze

    # Turns \$ in the text of root, outside math and code, into $;
    # whether it changed anything
    def unescape_dollars(root)
      return false if root.nil?

      pattern = Regexp.union(*get_math_patterns['include'], ESCAPED_DOLLAR)
      changed = false
      root.xpath('.//text()').each do |node|
        next unless node.content.include?('\\$')
        next if node.ancestors.any? { |a| UNESCAPED_ELEMENTS.include?(a.name) }

        text = node.content.gsub(pattern) { |match| match == '\\$' ? '$' : match }
        next if text == node.content

        node.content = text
        changed = true
      end
      changed
    end

    # root: where to look, the body by default
    def has_mathjax_expression?(doc, root = doc.at('body'))
      return true unless config['optimize']['enabled'] == true
      return false if root.nil? || !may_have_mathjax_expression?(root)
      scan_mathjax_expression(root) do
        return true
      end
      false
    end

    # Cheap pre-check: an expression needs an opening delimiter somewhere in
    # the body text, unless custom include patterns are configured.
    def may_have_mathjax_expression?(root)
      return true unless config['optimize']['include'].empty?
      text = root.text
      math_openers.any? { |opener| text.include?(opener) }
    end

    def math_openers
      math_spans.openers
    end

    # What counts as math, by this processor's settings
    def math_spans
      get_math_patterns['spans']
    end

    # Compiled once per config: config is frozen, so this can't go stale
    def get_math_patterns()
      return @math_patterns if @math_patterns_config.equal?(config)

      @math_patterns_config = config
      @math_patterns = build_math_patterns
    end

    def build_math_patterns
      spans = MathSpans.new(config)
      custom = config['optimize']['include'].map do |pattern|
        # group 1 is the expression, group 2 its body (here: all of it)
        /((#{pattern}))/
      end
      {
        'spans' => spans,
        'include' => (spans.patterns(MathSpans::ANY) + custom).freeze,
        # in markdown, math doesn't hold a blank line, which ends the
        # paragraph: kramdown takes a $$ block holding one as its own
        'markdown' => (spans.patterns(MathSpans::IN_PARAGRAPH) + custom).freeze,
        'exclude' => config['optimize']['exclude'].map { |pe| Regexp.new(pe) }.freeze
      }.freeze
    end

    # a dollar sign escaped for MathJax's processEscapes
    ESCAPED_DOLLAR = /(?<!\\)\\\$/
    # Elements whose text can't hold an expression for MathJax
    SKIPPED_ELEMENTS = ['code', 'pre', 'figure'].freeze
    # Children an element may have and still be scanned as one text:
    # inline elements, so a paragraph with bold or italic text counts,
    # but no blocks, whose delimiters mustn't pair across paragraphs
    SCANNED_CHILDREN = %w(
      text br span img svg a
      strong em b i u s del ins mark sub sup small abbr cite q time
    ).freeze

    # root: the body, or a fragment
    def scan_mathjax_expression(body, &block)
      patterns = get_math_patterns()

      each_scanned_element(body) do |node|
        children = scanned_children(node)
        # filter invalid nodes
        next if children.empty?

        # an element holding blocks is no one text, but its own text
        # nodes are (e.g. the \[...\] kramdown makes of a $$ block)
        texts =
          if children.all? { |child| SCANNED_CHILDREN.include?(child.name) }
            [scanned_text(node)]
          else
            children.select(&:text?).map(&:content)
          end
        patterns['include'].product(texts).each do |pattern, text|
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

    # Yield the body and its elements that could hold an expression,
    # leaving out code, pre, figure and non-math scripts with everything
    # inside them. An expression starts with the first character of an
    # opening delimiter, so only elements around a text node holding one
    # can match; they are yielded as they are found, so a caller looking
    # for any expression stops early. Custom include patterns have no
    # known delimiter, so every element is yielded.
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
        until node.nil?
          break ancestors = nil if skipped_node?(node)
          ancestors << node
          break if node.equal?(body)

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
      elements = [body]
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
