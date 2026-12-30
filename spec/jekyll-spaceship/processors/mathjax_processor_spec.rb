# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::MathjaxProcessor do
  # build_processor writes overrides into the shared Config store; start
  # every example from the defaults.
  before { Jekyll::Spaceship::Config.class_variable_get(:@@store).delete('mathjax-processor') }

  def mathjax(config = {})
    build_processor(described_class, config)
  end

  it 'sees math in markdown: math is not among its exclusions' do
    expect(mathjax.exclusions).to contain_exactly(:code, :liquid_filter)
  end

  def head_scripts(html)
    parse_html(html).css('head script')
  end

  def script_srcs(html)
    head_scripts(html).map { |s| s['src'] }.compact
  end

  describe 'default config' do
    it 'loads MathJax 3 from jsDelivr' do
      expect(described_class.config['src'])
        .to eq(['https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-mml-chtml.js'])
    end

    it 'does not load scripts from polyfill.io' do
      expect(described_class.config['src'].grep(/polyfill\.io/)).to be_empty
    end

    it 'uses string keys so user config merges into it' do
      expect(described_class.config['config'].keys).to eq(%w(tex svg))
    end
  end

  describe 'markdown stage' do
    def escaped(markdown)
      process_markdown(mathjax, markdown)
    end

    it 'keeps inline $ math intact through kramdown' do
      expect(markdown_to_html(escaped('$a_1 \\\\ b$'))).to include('$a_1 \\\\ b$')
    end

    it 'escapes $$ so kramdown does not turn it into its own math markup' do
      expect(markdown_to_html(escaped('$$x \\, y$$'))).to include('$$x \\, y$$')
    end

    it 'keeps \\( \\) delimiters intact through kramdown' do
      expect(markdown_to_html(escaped('\\(a\\)'))).to include('\\(a\\)')
    end

    it 'keeps \\[ \\] delimiters intact through kramdown' do
      expect(markdown_to_html(escaped('\\[a\\]'))).to include('\\[a\\]')
    end

    # #94: kramdown reads _ and * as emphasis unless they follow a letter
    it 'keeps underscores in math from becoming emphasis' do
      line = 'Function $+_{E}$ such that: $c_{1} +_{E} c_{2} = E_{pk}(a + b)$.'
      html = markdown_to_html(escaped(line))
      expect(html).to include('$+_{E}$', '$c_{1} +_{E} c_{2} = E_{pk}(a + b)$')
      expect(html).not_to include('<em>')
    end

    it 'keeps asterisks in math from becoming emphasis' do
      html = markdown_to_html(escaped('$a *b* c$ and $$x * y * z$$'))
      expect(html).to include('$a *b* c$', '$$x * y * z$$')
      expect(html).not_to include('<em>')
    end

    it 'still accepts an underscore escaped by hand, the old workaround' do
      expect(markdown_to_html(escaped('$+\\_{E}$'))).to include('$+_{E}$')
    end

    it 'leaves underscores outside math alone' do
      expect(markdown_to_html(escaped('_em_ and $x_1$'))).to include('<em>em</em>', '$x_1$')
    end

    # #81: a \\ ending a line became a <br>, so matrix rows ran together
    it 'keeps \\ at the end of a line in display math' do
      matrix = "$$\n\\begin{bmatrix}\na & b \\\\\nc & d\n\\end{bmatrix}\n$$"
      html = markdown_to_html(escaped(matrix))
      expect(html).not_to include('<br')
      expect(Nokogiri::HTML5.fragment(html).text.gsub(/ +\n/, "\n")).to include(matrix)
    end

    it 'keeps backslashes at the start of a line in display math' do
      math = "$$\n\\frac{a}{b}\n\\{x\\}\n$$"
      expect(Nokogiri::HTML5.fragment(markdown_to_html(escaped(math))).text).to include(math)
    end

    # #75: \$ is a dollar sign, for MathJax's processEscapes, not math
    it 'keeps \$ as an escaped dollar sign for MathJax' do
      html = markdown_to_html(escaped('It costs \$5 and \$6, while $x$ is math.'))
      expect(Nokogiri::HTML5.fragment(html).text).to eq("It costs \\$5 and \\$6, while $x$ is math.\n")
    end

    it 'does not start or end math at \$' do
      html = markdown_to_html(escaped('Pay \$5 for $a_1$ and \$6 for $b_2$.'))
      expect(Nokogiri::HTML5.fragment(html).text).to eq("Pay \\$5 for $a_1$ and \\$6 for $b_2$.\n")
    end

    it 'keeps \$ inside math as it is' do
      html = markdown_to_html(escaped('$\$5 + x$'))
      expect(Nokogiri::HTML5.fragment(html).text).to eq("$\\$5 + x$\n")
    end

    it 'leaves math inside inline code alone' do
      expect(escaped('`$x \\\\ y$`')).to eq('`$x \\\\ y$`')
    end

    it 'does not fail on text matching custom include patterns' do
      processor = mathjax('optimize' => { 'include' => ['MATH\{.*?\}'] })
      expect(process_markdown(processor, 'MATH{x}')).to eq('MATH{x}')
    end

    it 'leaves text without math alone' do
      expect(escaped('no math here')).to eq('no math here')
    end
  end

  describe 'html stage' do
    it 'injects the MathJax config when the page has math' do
      html = mathjax.on_handle_html(html_page('<p>$x$</p>'))
      expect(head_scripts(html).first.text).to start_with('MathJax={"tex":')
    end

    it 'injects the MathJax script when the page has math' do
      html = mathjax.on_handle_html(html_page('<p>$x$</p>'))
      expect(script_srcs(html)).to eq(described_class.config['src'])
    end

    it 'loads the MathJax scripts without blocking rendering, in order' do
      srcs = %w[https://a.example/one.js https://a.example/two.js]
      html = mathjax('src' => srcs).on_handle_html(html_page('<p>$x$</p>'))
      scripts = head_scripts(html).select { |s| s['src'] }
      expect(scripts.map { |s| s['src'] }).to eq(srcs)
      # defer keeps document order; async would run them as they arrive
      expect(scripts).to all(satisfy { |s| s.key?('defer') && !s.key?('async') })
    end

    it 'detects display math' do
      expect(script_srcs(mathjax.on_handle_html(html_page('<p>$$x$$</p>')))).not_to be_empty
    end

    it 'detects \\( \\) math' do
      expect(script_srcs(mathjax.on_handle_html(html_page('<p>\\(x\\)</p>')))).not_to be_empty
    end

    it 'detects math inside inline elements' do
      expect(script_srcs(mathjax.on_handle_html(html_page('<p><span>$x$</span></p>')))).not_to be_empty
    end

    # #83: a paragraph holding bold or italic text was never scanned
    it 'detects math in paragraphs with inline formatting' do
      [
        '<p>The <strong><em>negation</em></strong> of $p$ is $\\neg{p}$</p>',
        '<p><em>a</em> $x$ <b>b</b> <i>c</i> <sub>d</sub> <del>e</del> <mark>f</mark></p>',
        '<li><strong>x</strong> is $x$</li>',
        '<table><tr><td><em>x</em> $y$</td></tr></table>'
      ].each do |body|
        expect(script_srcs(mathjax.on_handle_html(html_page(body)))).not_to be_empty, body
      end
    end

    it 'still does not pair delimiters across paragraphs' do
      html = html_page('<div><p>costs $5</p><p><em>and</em> $6</p></div>')
      expect(mathjax.on_handle_html(html)).to equal(html)
    end

    it 'does not inject MathJax for escaped dollar signs alone' do
      html = html_page('<p>costs \$5 and \$6</p>')
      expect(mathjax.on_handle_html(html)).to equal(html)
    end

    it 'does not inject anything when the page has no math' do
      html = html_page('<p>no math</p>')
      expect(mathjax.on_handle_html(html)).to equal(html)
    end

    it 'ignores math inside code and pre' do
      html = html_page('<code>$x$</code><pre>$y$</pre>')
      expect(mathjax.on_handle_html(html)).to equal(html)
    end

    it 'skips the full scan when no delimiter appears in the page' do
      processor = mathjax
      expect(processor).not_to receive(:scan_mathjax_expression)
      html = html_page('<p>plain text, no math</p>')
      expect(processor.on_handle_html(html)).to equal(html)
    end

    it 'still scans when a delimiter appears in the page' do
      processor = mathjax
      expect(processor).to receive(:scan_mathjax_expression).and_call_original
      expect(script_srcs(processor.on_handle_html(html_page('<p>$x$</p>')))).not_to be_empty
    end

    it 'injects even without math when optimization is disabled' do
      html = mathjax('optimize' => { 'enabled' => false }).on_handle_html(html_page('<p>no</p>'))
      expect(script_srcs(html)).not_to be_empty
    end

    it 'leaves fragments without <head> untouched' do
      expect(mathjax.on_handle_html('<p>$x$</p>')).to eq('<p>$x$</p>')
    end

    it 'accepts a single src string' do
      html = mathjax('src' => 'https://x/mathjax.js').on_handle_html(html_page('<p>$x$</p>'))
      expect(script_srcs(html)).to eq(['https://x/mathjax.js'])
    end

    it 'detects custom include patterns' do
      processor = mathjax('optimize' => { 'include' => ['MATH\{.*?\}'] })
      expect(script_srcs(processor.on_handle_html(html_page('<p>MATH{x}</p>')))).not_to be_empty
    end

    it 'skips expressions matching exclude patterns' do
      html = html_page('<p>$skip$</p>')
      expect(mathjax('optimize' => { 'exclude' => ['\$skip\$'] }).on_handle_html(html)).to equal(html)
    end

    it 'marks the processor handled when injecting' do
      processor = mathjax
      processor.on_handle_html(html_page('<p>$x$</p>'))
      expect(processor.handled).to be true
    end
  end

  describe 'skip checks' do
    it 'needs an opening delimiter in markdown' do
      expect(['$x$', '\\(x\\)', 'plain'].map { |m| mathjax.markdown_may_apply?(m) }).to eq([true, true, false])
    end

    it 'needs an opening delimiter, or an entity that could hide one, in html' do
      expect(['<p>$$x$$</p>', '<p>&#36;x&#36;</p>', '<p>x</p>'].map { |h| mathjax.html_may_apply?(h) })
        .to eq([true, true, false])
    end

    it 'always applies when optimization is disabled' do
      expect(mathjax('optimize' => { 'enabled' => false }).html_may_apply?('<p>x</p>')).to be true
    end

    it 'always applies with custom include patterns' do
      processor = mathjax('optimize' => { 'include' => ['x+'] })
      expect([processor.markdown_may_apply?('y'), processor.html_may_apply?('y')]).to eq([true, true])
    end
  end

  describe 'scanning without changing the page' do
    def math?(body)
      mathjax.has_mathjax_expression?(Nokogiri::HTML5(html_page(body)))
    end

    it 'finds an expression next to inline code' do
      expect(math?('<p>$x$ and <code>c</code></p>')).to be true
    end

    it 'finds an expression whose delimiters sit around an element' do
      expect(math?('<p>$<span>x</span>$</p>')).to be true
    end

    it 'ignores an expression made of text inside code' do
      expect(math?('<p>$<code>x</code>$</p>')).to be false
    end

    it 'stops looking at the first expression found' do
      checks = lambda do |body|
        processor = mathjax
        count = 0
        allow(processor).to receive(:skipped_node?).and_wrap_original do |original, node|
          count += 1
          original.call(node)
        end
        expect(processor.has_mathjax_expression?(Nokogiri::HTML5(html_page(body)))).to be true
        count
      end
      # later paragraphs with math are never looked at
      expect(checks.call('<p>$a$</p>' * 5)).to eq(checks.call('<p>$a$</p>'))
    end

    it 'ignores scripts other than math scripts' do
      expect(math?("<script>var a = '$x$';</script>")).to be false
      expect(math?('<script type="math/tex">$x$</script>')).to be true
    end

    it 'does not scan an element holding block content as one text' do
      expect(math?('<div>$x<p>y</p>$</div>')).to be false
    end

    it 'scans every element with custom include patterns' do
      processor = mathjax('optimize' => { 'include' => ['@@\\w+@@'] })
      doc = ->(body) { Nokogiri::HTML5(html_page(body)) }
      expect(processor.has_mathjax_expression?(doc.call('<p><code>@@x@@</code></p><p>@@y@@</p>'))).to be true
      expect(processor.has_mathjax_expression?(doc.call('<p><code>@@x@@</code></p>'))).to be false
    end

    it 'keeps expressions that match no exclude pattern' do
      expect(mathjax('optimize' => { 'exclude' => ['nope'] })
        .has_mathjax_expression?(Nokogiri::HTML5(html_page('<p>$x$</p>')))).to be true
    end

    it 'finds nothing in a fragment without <body>' do
      expect(mathjax.has_mathjax_expression?(Nokogiri::HTML5.fragment('<p>$x$</p>'))).to be false
    end

    it 'leaves the page untouched' do
      doc = Nokogiri::HTML5(html_page('<p>$x$ <code>c</code></p><pre>p</pre>'))
      before = doc.to_html
      mathjax.has_mathjax_expression?(doc)
      expect(doc.to_html).to eq(before)
    end
  end
end
