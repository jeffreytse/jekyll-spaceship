# frozen_string_literal: true

# README "2. MathJax Usage" and the mathjax-processor configuration.
RSpec.describe 'MathJax usage (README)' do
  def scripts(doc)
    doc.css('head script')
  end

  def mathjax_src(doc)
    scripts(doc).map { |s| s['src'] }.compact
  end

  describe 'How to use' do
    let(:doc) do
      render_page(<<~MD, layout: :default)
        $a * b = c ^ b$

        $2^{\\frac{n-1}{3}}$

        $\\int\\_a^b f(x)\\,dx.$
      MD
    end

    it 'keeps $...$ expressions in the page for MathJax to render' do
      expect(doc.css('body p').map(&:text)).to eq([
        '$a * b = c ^ b$',
        '$2^{\frac{n-1}{3}}$',
        '$\int_a^b f(x)\,dx.$'
      ])
    end

    it 'does not let markdown turn * into emphasis inside math' do
      expect(doc.at('body em')).to be_nil
    end

    it 'adds the MathJax config to <head>' do
      config = scripts(doc).map(&:text).find { |t| t.start_with?('MathJax=') }
      expect(JSON.parse(config.delete_prefix('MathJax='))['tex']['inlineMath'])
        .to eq([['$', '$'], ['\\(', '\\)']])
    end

    it 'adds the MathJax script from jsdelivr' do
      expect(mathjax_src(doc)).to eq(['https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-mml-chtml.js'])
    end

    it 'does not load anything from polyfill.io' do
      expect(doc.to_html).not_to include('polyfill.io')
    end

    it 'writes a dollar sign for \\$, with or without math on the page' do
      expect(render_page("Price is \\$5 only.\n", layout: :default).at('body p').text).to eq('Price is $5 only.')
      math = render_page("Price is \\$5 for $x$.\n", layout: :default)
      # MathJax shows \$ as a dollar sign
      expect([math.at('body p').text, mathjax_src(math).size]).to eq(['Price is \\$5 for $x$.', 1])
    end

    it 'does not take prices for math' do
      doc = render_page("Costs $5 for *one* and $10 for __two__ items.\n", layout: :default)
      expect(doc.at('body p').inner_html).to eq('Costs $5 for <em>one</em> and $10 for <strong>two</strong> items.')
      expect(scripts(doc)).to be_empty
    end

    it 'leaves code, link URLs and raw html blocks as written' do
      doc = render_page(<<~MD, layout: :default)
        Text

            indented $a_b * c$

        ~~~
        tilde $a_b * c$
        ~~~

        See [a](https://x.com/?a=$1_b&c=$2_d) here.

        <div>
        raw $x_1 * y_2$
        </div>
      MD
      expect(doc.css('body pre').map(&:text)).to eq(["indented $a_b * c$\n", "tilde $a_b * c$\n"])
      expect(doc.at('body a')['href']).to eq('https://x.com/?a=$1_b&c=$2_d')
      expect(doc.css('body > div').last.text).to eq("\nraw $x_1 * y_2$\n")
      expect(doc.to_html).not_to include('\\_', '\\*')
    end

    it 'keeps a LaTeX environment inside $$ for MathJax' do
      doc = render_page("$$\n\\begin{align}\nx &= y \\\\\nz &= w\n\\end{align}\n$$\n", layout: :default)
      expect(doc.at('body p').text).to eq("$$\n\\begin{align}\nx &= y \\\\ \nz &= w\n\\end{align}\n$$")
      expect(doc.at('body br')).to be_nil
      expect(mathjax_src(doc)).not_to be_empty
    end

    it 'does not take a bare LaTeX environment, without $$, for math' do
      doc = render_page("\\begin{align}\nx &= y\n\\end{align}\n", layout: :default)
      expect(scripts(doc)).to be_empty
    end

    it 'keeps a $$ block holding a blank line, with $$ on lines of their own' do
      doc = render_page("Text\n\n$$\na_1 * b_1\n\nc = d\n$$\n\nmore\n", layout: :default)
      expect(doc.at('body').text).to include("\\[a_1 * b_1\n\nc = d\\]")
      expect(mathjax_src(doc)).not_to be_empty
    end

    it 'adds nothing to a layout that loads MathJax itself' do
      layout = <<~HTML
        <!DOCTYPE html>
        <html>
        <head><title>page</title>
        <script>window.MathJax = { tex: { inlineMath: [['$', '$']] } };</script>
        <script src="https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-svg.js" defer></script>
        </head>
        <body>
        {{ content }}
        </body>
        </html>
      HTML
      doc = render_page("$x$ costs \\$5\n", layout: layout)
      expect(mathjax_src(doc)).to eq(['https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-svg.js'])
      expect(scripts(doc).size).to eq(2)
      expect(doc.at('body p').text).to eq('$x$ costs \\$5')
    end
  end

  describe 'Performance optimization' do
    it 'does not add MathJax to pages without math' do
      doc = render_page("Just text.\n", layout: :default)
      expect(scripts(doc)).to be_empty
    end

    it 'ignores dollar signs inside code' do
      doc = render_page("`$x$` and\n\n```\n$$y$$\n```\n", layout: :default)
      expect(scripts(doc)).to be_empty
    end

    it 'adds MathJax to every page when optimize is disabled' do
      doc = render_page("Just text.\n", layout: :default,
                        config: { 'mathjax-processor' => { 'optimize' => { 'enabled' => false } } })
      expect(mathjax_src(doc)).not_to be_empty
    end

    it 'skips expressions matching an exclude pattern' do
      doc = render_page("$x$\n", layout: :default,
                        config: { 'mathjax-processor' => { 'optimize' => { 'exclude' => ['\$x\$'] } } })
      expect(scripts(doc)).to be_empty
    end

    it 'detects expressions matching an include pattern' do
      doc = render_page("Value @@x@@ here\n", layout: :default,
                        config: { 'mathjax-processor' => { 'optimize' => { 'include' => ['@@.+?@@'] } } })
      expect(mathjax_src(doc)).not_to be_empty
    end
  end

  describe 'configuration' do
    it 'loads a custom MathJax src' do
      doc = render_page("$x$\n", layout: :default,
                        config: { 'mathjax-processor' => { 'src' => ['https://example.com/mathjax.js'] } })
      expect(mathjax_src(doc)).to eq(['https://example.com/mathjax.js'])
    end

    it 'accepts src as a single string' do
      doc = render_page("$x$\n", layout: :default,
                        config: { 'mathjax-processor' => { 'src' => 'https://example.com/mathjax.js' } })
      expect(mathjax_src(doc)).to eq(['https://example.com/mathjax.js'])
    end

    it 'does not touch pages without layout (no <head>)' do
      html = render_page_html("$x$\n")
      expect(html).not_to include('MathJax')
    end

    it 'writes \\$ as a dollar sign on pages without layout and without math' do
      expect(render_page_html("Price is \\$5 only.\n")).to eq("<p>Price is $5 only.</p>\n")
    end
  end
end
