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
      # pre-handle mathjax expressions in markdown
      patterns = get_math_patterns()
      patterns['include'].each do |pattern|
        content.scan(pattern) do |result|
          expr = result[0]
          body = result[1]
          next if body.size.zero?
          is_excluded = false
          patterns['exclude'].each do |pe|
            break is_excluded = true if expr.match(pe)
          end
          next if is_excluded
          # The last two subs double the backslash of \( \) and \[ \]
          # delimiters, which kramdown otherwise treats as escaped brackets;
          # they write 4 because the gsub below collapses "\\" to "\" in its
          # replacement string. (No comments inside the chain: Ruby < 2.7
          # rejects them before a leading-dot call.) The last gsub escapes
          # _ and *, which kramdown reads as emphasis after a non-letter.
          escaped_expr = expr
            .gsub(/(?<!^)\\(?!\S$)/, '\\\\\\\\')
            .gsub(/(?<!\\)\$\$/, '\\\$\\\$')
            .gsub(/\\\\(?=\s)/, '\\\\\\\\\\')
            .gsub(/\\ /, '\\\\\\ ')
            .sub(/\A\\(?=[(\[])/) { '\\' * 4 }
            .sub(/\\(?=[)\]]\z)/) { '\\' * 4 }
            .gsub(/(?<!\\)[_*]/) { |c| "\\\\#{c}" }
          content = content.gsub(expr, escaped_expr)
        end
      end
      content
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
      patterns = []
      math_patterns = []
      ['tex', 'tex2jax'].each do |t|
        ['inlineMath', 'displayMath'].each do |m|
          r = config.dig('config', t, m)
          r&.each do |i|
            btag = Regexp.escape(i[0])
            etag = Regexp.escape(i[1])
            patterns <<= /((?<!\\\\)#{btag}([\s\S]*?)(?<!\\\\)#{etag})/
          end
        end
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
