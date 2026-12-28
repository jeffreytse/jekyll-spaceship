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
            break is_excluded = true if expr.match(/#{pe}/)
          end
          next if is_excluded
          # The last two subs double the backslash of \( \) and \[ \]
          # delimiters, which kramdown otherwise treats as escaped brackets;
          # they write 4 because the gsub below collapses "\\" to "\" in its
          # replacement string. (No comments inside the chain: Ruby < 2.7
          # rejects them before a leading-dot call.)
          escaped_expr = expr
            .gsub(/(?<!^)\\(?!\S$)/, '\\\\\\\\')
            .gsub(/(?<!\\)\$\$/, '\\\$\\\$')
            .gsub(/\\\\(?=\s)/, '\\\\\\\\\\')
            .gsub(/\\ /, '\\\\\\ ')
            .sub(/\A\\(?=[(\[])/) { '\\' * 4 }
            .sub(/\\(?=[)\]]\z)/) { '\\' * 4 }
          content = content.gsub(expr, escaped_expr)
        end
      end
      content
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
      openers = ['tex', 'tex2jax'].flat_map do |t|
        ['inlineMath', 'displayMath'].flat_map do |m|
          (config.dig('config', t, m) || []).map(&:first)
        end
      end
      openers.any? { |opener| text.include?(opener) }
    end

    def get_math_patterns()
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
        'include' => patterns,
        'exclude' => config['optimize']['exclude']
      }
    end

    def scan_mathjax_expression(doc, &block)
      patterns = get_math_patterns()
      doc = doc.clone

      # remove code, pre, figure nodes
      doc.css('body code, body pre, body figure').each do |node|
        node.remove
      end

      # remove scripting mathjax expression
      doc.css('body script').each do |node|
        next if node['type']&.match(/math\/tex/)
        node.remove
      end

      # scan mathjax expressions
      doc.css('body *').each do |node|
        # filter invalid nodes
        next if node.children.size == 0
        invalid = false
        node.children.each do |child|
          unless [
              'text', 'br', 'span',
              'img', 'svg', 'a'
          ].include? child.name
            break invalid = true
          end
        end
        next if invalid

        patterns['include'].each do |pattern|
          # check normal mathjax expression
          node.content.scan(pattern) do |result|
            expr = result[0]
            body = result[1]
            next if body.size.zero?
            is_excluded = false
            patterns['exclude'].each do |pe|
              break is_excluded = true if expr.match(/#{pe}/)
            end
            next if is_excluded
            block.call(node, expr)
          end
        end
      end
    end
  end
end
