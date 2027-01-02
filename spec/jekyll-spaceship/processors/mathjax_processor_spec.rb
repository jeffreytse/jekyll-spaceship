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

    # svg settings are read by the SVG output only, which tex-mml-chtml
    # doesn't load
    it 'uses string keys so user config merges into it, with no svg settings' do
      expect(described_class.config['config'].keys).to eq(%w(tex))
    end

    it 'documents the hash of its default config script' do
      html = build_processor(described_class).on_handle_html(html_page('<p>$x$</p>'))
      script = head_scripts(html).find { |s| s['src'].nil? }.text
      digest = Base64.strict_encode64(Digest::SHA256.digest(script))
      readme = File.read(File.expand_path('../../../README.md', __dir__))
      expect(readme).to include("'sha256-#{digest}'")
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

    # what kramdown doesn't read as markdown is left as written: the page
    # is what plain kramdown makes of it
    describe 'text kramdown does not parse as markdown' do
      def same_as_kramdown(source)
        expect(markdown_to_html(escaped(source))).to eq(markdown_to_html(source))
      end

      it 'leaves indented code blocks alone' do
        same_as_kramdown("Text\n\n    indented $a_b * c$ and \\$5\n\nmore\n")
        same_as_kramdown("    first $a_b * c$\n")
        same_as_kramdown("# Title\n    code $a_b * c$\n")
        same_as_kramdown("Text\n\n\tcode $a_b * c$\n")
        same_as_kramdown("> Quote\n>\n>     code $a_b * c$\n")
      end

      it 'leaves code indented in a list item alone' do
        same_as_kramdown("- item\n\n      code $a_b * c$\n")
      end

      it 'leaves code following a fenced block alone' do
        same_as_kramdown("```\nx\n```\n    code $a_b * c$\n")
      end

      it 'still sees math on lines continuing a paragraph or a list item' do
        [
          "Text\n    $x *y* z_1$\n",
          "- item\n\n    $x *y* z_1$\n",
          "1. item\n\n    $x *y* z_1$\n",
          "`code` and\n    $x *y* z_1$\n"
        ].each do |source|
          html = markdown_to_html(escaped(source))
          expect(html).to include('$x *y* z_1$'), source
          expect(html).not_to include('<em>'), source
        end
      end

      it 'leaves ~~~ fenced code alone' do
        same_as_kramdown("~~~\ntilde $a_b * c$ code\n~~~\n")
        same_as_kramdown("~~~ ruby\nx = \"$a_b * c$\"\n~~~\n\n$x$\n")
      end

      it 'leaves link and image destinations alone' do
        same_as_kramdown("See [a](https://x.com/?a=$1_b&c=$2_d) here.\n")
        same_as_kramdown("![i](/a_$1_b.png \"t $1_b\") and [b](</a b?x=$1_c>)\n")
        same_as_kramdown("<https://x.com/?a=$1_b&c=$2_d>\n")
      end

      it 'leaves reference definitions alone' do
        same_as_kramdown("See [a][id].\n\n[id]: https://x.com/?a=$1_b&c=$2_d \"$1_t\"\n")
      end

      it 'still sees math in link text' do
        html = markdown_to_html(escaped('[$x *y* z_1$](https://x.com/?a=$1_b)'))
        expect(Nokogiri::HTML5.fragment(html).at('a').text).to eq('$x *y* z_1$')
        expect(Nokogiri::HTML5.fragment(html).at('a')['href']).to eq('https://x.com/?a=$1_b')
      end

      it 'leaves block-level raw html alone' do
        same_as_kramdown("<div>\nraw $x_1 * y_2$ and \\$5\n</div>\n")
        same_as_kramdown("Text\n<div class=\"a\">\n<div>\n</div>\nraw $x_1 * y_2$\n</div>\n")
        same_as_kramdown("<!-- $x_1 * y_2$ -->\n")
        same_as_kramdown("<script>\nvar a = '$x_1 * y_2$';\n</script>\n")
      end

      it 'still sees math after a raw html block, and in a span' do
        html = markdown_to_html(escaped("<div>raw $a_b$</div> $x *y* z_1$\n\n<span>$x *y* z_1$</span>\n"))
        expect(html).to include('<div>raw $a_b$</div>')
        expect(html.scan('$x *y* z_1$').size).to eq(2)
        expect(html).not_to include('<em>')
      end

      it 'still sees math in html parsed as markdown' do
        html = markdown_to_html(escaped("<div markdown=\"1\">\n$x *y* z_1$\n\n<div>\nraw $a_b$\n</div>\n</div>\n"))
        expect(html).to include('$x *y* z_1$', "raw $a_b$\n")
        expect(html).not_to include('<em>')
      end

      it 'leaves raw html and references alone after characters of more than one byte' do
        markdown = "♜ ♝ ♛ $x_1$\n\n<div>\nraw $a_b$ ♚\n</div>\n\n[ref ♞]: /a_b.jpg \"An_image\"\n\n$y_1$ ♟\n"
        expect(process_markdown(mathjax, markdown))
          .to eq("♜ ♝ ♛ $x\\_1$\n\n<div>\nraw $a_b$ ♚\n</div>\n\n[ref ♞]: /a_b.jpg \"An_image\"\n\n$y\\_1$ ♟\n")
      end

      it 'sees math in block html when kramdown parses it (parse_block_html)' do
        processor = mathjax
        site = double(config: { 'kramdown' => { 'parse_block_html' => true } })
        processor.instance_variable_set(:@page, double(site: site))
        expect(process_markdown(processor, "<div>\n$x *y* z_1$\n</div>\n"))
          .to eq("<div>\n$x \\*y\\* z\\_1$\n</div>\n")
      end
    end

    # a $ opens math before a non-space and closes it after one, unless a
    # digit follows: prices aren't paired
    describe 'dollar pairing' do
      it 'pairs $ with whitespace just inside with dollars.allow_space' do
        processor = mathjax('dollars' => { 'allow_space' => true })
        expect(process_markdown(processor, 'a $ x_1 $ b')).to eq('a $ x\\_1 $ b')
      end

      it 'closes math before a digit with dollars.allow_digits' do
        processor = mathjax('dollars' => { 'allow_digits' => true })
        expect(process_markdown(processor, '$x_1$5')).to eq('$x\\_1$5')
      end

      it 'takes no $ for math when inlineMath has no $ pair' do
        processor = mathjax('config' => { 'tex' => { 'inlineMath' => [['\\(', '\\)']] } })
        expect(process_markdown(processor, '$x_1$ and \\(y_1\\)')).to eq('$x_1$ and \\\\(y\\_1\\\\)')
      end

      it 'takes no $$ for math when displayMath has no $$ pair' do
        processor = mathjax('config' => { 'tex' => { 'displayMath' => [['\\[', '\\]']] } })
        expect(process_markdown(processor, '$$x_1$$')).to eq('$$x_1$$')
      end

      describe 'the warning for $ with whitespace just inside' do
        def page(name = 'notes/page.md')
          double(relative_path: name, site: double(time: Time.at(0)))
        end

        def warnings(processor, markdown, page = self.page)
          processor.instance_variable_set(:@page, page)
          logged { process_markdown(processor, markdown) }
        end

        it 'names the page and says what to write' do
          log = warnings(mathjax, "a $ x_1 $ b\n")
          expect(log).to include('notes/page.md', '$ x_1 $', '`$x$`', 'mathjax.dollars.allow_space: true')
        end

        it 'warns once per page' do
          processor = mathjax
          page = self.page('once.md')
          log = warnings(processor, "$ a $ and $ b $\n", page) + warnings(processor, "$ a $\n", page)
          expect(log.scan('once.md').size).to eq(1)
        end

        it 'does not warn for prices, for math, or with allow_space' do
          expect(warnings(mathjax, "Costs $5 for one and $ 10.\n")).to eq('')
          expect(warnings(mathjax, "$x$ and $$ y $$\n")).to eq('')
          expect(warnings(mathjax('dollars' => { 'allow_space' => true }), "a $ x $ b\n")).to eq('')
        end
      end

      it 'does not pair prices' do
        source = "Costs $5 for *one* and $10 for __two__ items.\n"
        expect(escaped(source)).to eq(source)
        html = markdown_to_html(escaped(source))
        expect(html).to include('<em>one</em>', '<strong>two</strong>')
      end

      it 'does not take a $ before a space, or after one, for a delimiter' do
        expect(escaped('a $ x_1 $ b')).to eq('a $ x_1 $ b')
        expect(escaped('a $x_1 $ b')).to eq('a $x_1 $ b')
        expect(escaped('a $ x_1$ b')).to eq('a $ x_1$ b')
      end

      it 'does not close math at a $ followed by a digit' do
        expect(escaped('$x_1$5')).to eq('$x_1$5')
      end

      it 'does not pair $ across paragraphs' do
        expect(escaped("a $x_1\n\ny_2$ b")).to eq("a $x_1\n\ny_2$ b")
      end

      it 'still pairs $$ with spaces inside' do
        expect(escaped('$$ x_1 $$')).to eq('\\$\\$ x\\_1 \\$\\$')
      end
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
      html = mathjax.on_handle_html(html_page('<p>costs \$5 and \$6</p>'))
      expect(head_scripts(html)).to be_empty
    end

    # without MathJax, nothing would turn \$ into a dollar sign
    it 'turns \$ into $ on a page left without MathJax, outside code' do
      processor = mathjax
      html = processor.on_handle_html(html_page('<p>costs \$5 and <em>\$6</em></p><pre>\$7</pre><code>\$8</code>'))
      doc = parse_html(html)
      expect(doc.at('p').text).to eq('costs $5 and $6')
      expect([doc.at('pre').text, doc.at('code').text]).to eq(['\$7', '\$8'])
      expect(processor.handled).to be true
    end

    it 'turns \$ into $ on a page without layout (no <head>) and without math' do
      processor = mathjax
      expect(processor.on_handle_html("<p>Price is \\$5 only.</p>\n<pre>\\$6</pre>\n"))
        .to eq("<p>Price is $5 only.</p>\n<pre>\\$6</pre>\n")
      expect(processor.handled).to be true
    end

    it 'keeps \$ on a page without layout that has math, and adds no script' do
      html = "<p>Price is \\$5 for $x$.</p>\n"
      expect(mathjax.on_handle_html(html)).to equal(html)
    end

    it 'keeps \$ for MathJax on a page with math' do
      html = mathjax.on_handle_html(html_page('<p>costs \$5 for $x$</p>'))
      expect(parse_html(html).at('p').text).to eq('costs \$5 for $x$')
    end

    it 'keeps \$ when MathJax is added to every page' do
      html = mathjax('optimize' => { 'enabled' => false }).on_handle_html(html_page('<p>costs \$5</p>'))
      expect(parse_html(html).at('p').text).to eq('costs \$5')
    end

    it 'does not pair prices, nor $ next to a space' do
      [
        '<p>Costs $5 for <em>one</em> and $10 for <strong>two</strong> items.</p>',
        '<p>a $ x $ b</p>', '<p>a $x $ b</p>', '<p>$x$5</p>'
      ].each do |body|
        html = html_page(body)
        expect(mathjax.on_handle_html(html)).to equal(html), body
      end
      expect(script_srcs(mathjax.on_handle_html(html_page('<p>$$ x $$</p>')))).not_to be_empty
    end

    it 'follows the dollars settings' do
      spaced = mathjax('dollars' => { 'allow_space' => true }).on_handle_html(html_page('<p>a $ x $ b</p>'))
      digits = mathjax('dollars' => { 'allow_digits' => true }).on_handle_html(html_page('<p>$x$5</p>'))
      expect([script_srcs(spaced), script_srcs(digits)]).to all(be_any)
    end

    it 'finds no $ math when inlineMath has no $ pair' do
      processor = mathjax('config' => { 'tex' => { 'inlineMath' => [['\\(', '\\)']] } })
      html = html_page('<p>$x$</p>')
      expect(processor.on_handle_html(html)).to equal(html)
    end

    describe 'with MathJax loaded by the page itself' do
      it 'adds neither its config nor its script' do
        [
          '<script src="https://cdn.example.com/MathJax/tex-chtml.js" defer></script>',
          '<script>window.MathJax = { tex: {} };</script>',
          '<script>MathJax={"tex":{}}</script>'
        ].each do |head|
          html = html_page('<p>$x$ and \$5</p>', head: head)
          expect(mathjax.on_handle_html(html)).to equal(html), head
        end
      end

      it 'still adds them for a script that only mentions MathJax' do
        html = html_page('<p>$x$</p>', head: '<script>if (window.MathJax) { go(); }</script>')
        expect(script_srcs(mathjax.on_handle_html(html))).not_to be_empty
      end
    end

    it 'keeps the config script from closing early' do
      macro = '</script><script>alert(1)</script>'
      html = mathjax('config' => { 'tex' => { 'macros' => { 'x' => macro } } }).on_handle_html(html_page('<p>$x$</p>'))
      scripts = head_scripts(html)
      expect(scripts.size).to eq(2)
      expect(scripts.first.text).to include('<\/script>')
      expect(JSON.parse(scripts.first.text.delete_prefix('MathJax='))['tex']['macros']['x']).to eq(macro)
    end

    it 'writes the src as an attribute value' do
      src = 'https://x.example/a.js" onload="alert(1)'
      scripts = head_scripts(mathjax('src' => [src]).on_handle_html(html_page('<p>$x$</p>'))).select { |s| s['src'] }
      expect(scripts.map { |s| [s['src'], s['onload']] }).to eq([[src, nil]])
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
