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
        $ a * b = c ^ b $

        $ 2^{\\frac{n-1}{3}} $

        $ \\int\\_a^b f(x)\\,dx. $
      MD
    end

    it 'keeps $...$ expressions in the page for MathJax to render' do
      expect(doc.css('body p').map(&:text)).to eq([
        '$ a * b = c ^ b $',
        '$ 2^{\frac{n-1}{3}} $',
        '$ \int_a^b f(x)\,dx. $'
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
      pending 'known bug: include patterns are wrapped in a single capture group, ' \
              'but MathjaxProcessor reads result[1].size, raising NoMethodError'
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
  end
end
