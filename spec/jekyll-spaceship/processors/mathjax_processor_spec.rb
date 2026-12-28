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
end
