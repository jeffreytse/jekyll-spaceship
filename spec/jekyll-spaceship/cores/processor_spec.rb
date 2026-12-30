# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::Processor do
  # A processor defined inside the spec, as a contributor would write one.
  def define_processor(&block)
    klass = Class.new(described_class, &block)
    allow(klass).to receive(:name).and_return('Jekyll::Spaceship::DummyProcessor')
    klass
  end

  describe 'class level declarations' do
    it 'uses the normal priority by default' do
      expect(define_processor {}.new.priority).to eq(described_class::DEFAULT_PRIORITY)
    end

    it 'maps priority names to numbers' do
      processor = define_processor { priority :highest }.new
      expect(processor.priority).to eq(40)
    end

    it 'keeps declarations per class regardless of definition order' do
      high = define_processor { priority :high }
      low = define_processor { priority :lowest }
      expect([high.new.priority, low.new.priority]).to eq([30, 0])
    end

    it 'keeps declarations for every instance of a class' do
      klass = define_processor { priority :high }
      expect([klass.new.priority, klass.new.priority]).to eq([30, 30])
    end

    it 'registers for page and document render hooks by default' do
      expect(define_processor {}.new.registers).to eq([
        [:pages, [:pre_render, :post_render]],
        [:documents, [:pre_render, :post_render]]
      ])
    end

    it 'uses custom hook registrations' do
      processor = define_processor { register :site, :post_write }.new
      expect(processor.registers).to eq([[:site, [:post_write]]])
    end

    it 'excludes code, math and liquid by default' do
      expect(define_processor {}.new.exclusions).to eq([:code, :math, :liquid_filter])
    end

    it 'uses custom exclusions' do
      expect(define_processor { exclude :none }.new.exclusions).to eq([:none])
    end

    it 'gives built-in processors their declared priorities' do
      priorities = [
        Jekyll::Spaceship::TableProcessor,
        Jekyll::Spaceship::PolyfillProcessor,
        Jekyll::Spaceship::ElementProcessor
      ].map { |klass| klass.new.priority }
      expect(priorities).to eq([20, 30, 0])
    end
  end

  describe 'config' do
    let(:klass) do
      define_processor do
        def self.config
          { 'list' => ['a'], 'nested' => { 'mode' => 'x' }, 'src' => 's' }
        end

        def self.normalize_config(config)
          config['src'] = [config['src']] if config['src'].is_a?(String)
          config
        end
      end
    end

    it 'is frozen all the way down, so no page can change it for the next' do
      config = klass.new.config
      expect(config).to be_frozen
      expect(config['nested']).to be_frozen
      expect(config['list']).to be_frozen
      expect { config['nested']['mode'] = 'y' }.to raise_error(FrozenError)
    end

    it 'is normalized once when loaded' do
      expect(klass.new.config['src']).to eq(['s'])
    end

    it 'leaves the shared config store unfrozen' do
      klass.new
      store = Jekyll::Spaceship::Config.class_variable_get(:@@store)
      expect(store['dummy-processor']).not_to be_frozen
    end
  end

  describe '#filename' do
    it 'derives the config section name from the class name' do
      expect(Jekyll::Spaceship::MathjaxProcessor.new.filename).to eq('mathjax-processor')
    end
  end

  describe 'exclusions' do
    subject(:processor) { define_processor {}.new }

    it 'hides inline code and liquid from handlers' do
      content = processor.pre_exclude('a `code` {{ var }} {% tag %} b')
      expect(content).not_to include('code', '{{', '{%')
    end

    it 'hides math from handlers' do
      expect(processor.pre_exclude('a $x$ b')).not_to include('$x$')
    end

    it 'hides display math from handlers' do
      expect(processor.pre_exclude('a $$x$$ b')).not_to include('$$x$$')
    end

    it 'does not treat a single dollar sign as math' do
      expect(processor.pre_exclude('costs $5 today')).to eq('costs $5 today')
    end

    it 'restores the original content' do
      markdown = "a `code` and\n```\nblock\n```\n$$x$$ {{ v }}"
      expect(processor.post_exclude(processor.pre_exclude(markdown))).to eq(markdown)
    end

    it 'restores repeated identical snippets' do
      markdown = '`x` and `x` and `x`'
      expect(processor.post_exclude(processor.pre_exclude(markdown))).to eq(markdown)
    end

    it 'restores code hidden inside hidden math' do
      markdown = 'a $`x` + y$ b'
      hidden = processor.pre_exclude(markdown)
      expect(hidden).not_to include('`x`', '$')
      expect(processor.post_exclude(hidden)).to eq(markdown)
    end

    it 'leaves marker-like text it did not create alone' do
      processor.pre_exclude('`x`')
      foreign = "<!JEKYLL@#{processor.object_id}@99> and <!JEKYLL@1@0>"
      expect(processor.post_exclude(foreign)).to eq(foreign)
    end

    it 'does not exclude escaped backticks' do
      expect(processor.pre_exclude('\`not code\`')).to eq('\`not code\`')
    end

    it 'can look up an excluded snippet by its marker' do
      marker = processor.pre_exclude('`code`')
      expect(processor.get_exclusion(marker)[:content]).to eq('`code`')
    end
  end

  describe '#on_handle_html' do
    let(:klass) do
      define_processor do
        def on_handle_html_document(doc)
          node = doc.at('p.change')
          return if node.nil?
          node.content = 'changed'
          self.handled = true
        end
      end
    end

    it 'returns the same string when the document was not modified' do
      html = '<p>keep &amp; me</p>'
      expect(klass.new.on_handle_html(html)).to equal(html)
    end

    it 'serializes the document when it was modified' do
      expect(klass.new.on_handle_html('<p class="change">x</p>')).to eq('<p class="change">changed</p>')
    end

    it 'marks the processor as handled' do
      processor = klass.new
      processor.on_handle_html('<p class="change">x</p>')
      expect(processor.handled).to be true
    end

    it 'returns content unchanged for processors without a document handler' do
      expect(define_processor {}.new.on_handle_html('<p>x</p>')).to eq('<p>x</p>')
    end
  end

  describe '.escape_html' do
    it 'unescapes ampersands in query strings of links' do
      html = '<a href="https://a.com/x?a=1&amp;b=2">l</a>'
      expect(described_class.escape_html(html)).to eq('<a href="https://a.com/x?a=1&b=2">l</a>')
    end

    it 'leaves other ampersands alone' do
      expect(described_class.escape_html('<p>Tom &amp; Jerry</p>')).to eq('<p>Tom &amp; Jerry</p>')
    end
  end

  describe '.make_img_tag' do
    it 'leaves an svg without a css class as it is' do
      tag = described_class.make_img_tag('type' => 'image/svg+xml', 'body' => '<svg class="f"></svg>', 'class' => '')
      expect(tag).to eq('<svg class="f"></svg>')
    end

    it 'links to the url' do
      tag = described_class.make_img_tag('type' => 'url', 'body' => 'https://x/a.svg', 'class' => 'c')
      expect(tag).to eq('<img class="c" src="https://x/a.svg">')
    end

    it 'inlines svg without the xml declaration and comments' do
      body = '<?xml version="1.0"?><!-- c --><svg width="1"></svg>'
      tag = described_class.make_img_tag('type' => 'image/svg+xml', 'body' => body, 'class' => 'c')
      expect(tag).to eq('<svg class="c" width="1"></svg>')
    end

    it 'embeds other images as base64 data urls' do
      tag = described_class.make_img_tag('type' => 'image/png', 'body' => 'PNG', 'class' => 'c')
      expect(tag).to include('src="data:image/png;base64, UE5H')
    end
  end

  describe '.fetch_img_data' do
    it 'returns the type and body of the response' do
      stub_http('https://x/a.svg', body: '<svg></svg>', content_type: 'image/svg+xml')
      expect(described_class.fetch_img_data('https://x/a.svg'))
        .to eq('type' => 'image/svg+xml', 'body' => '<svg></svg>')
    end

    it 'returns nil and logs when the request fails' do
      stub_http('https://x/a.svg', body: 'nope', status: 500)
      log = logged { expect(described_class.fetch_img_data('https://x/a.svg')).to be_nil }
      expect(log).to match(%r{https://x/a\.svg returned 500: nope})
    end

    it 'logs the status, not a long or markup error body' do
      long = 'https://x/' + ('a' * 100)
      stub_http(long, body: '<svg>an error image</svg>', status: 400)
      log = logged { described_class.fetch_img_data(long) }
      expect(log).to match(%r{https://x/a{70}\.\.\. returned 400\z}).and(satisfy { |l| !l.include?('<svg') })
    end

    it 'requests each URL only once' do
      stub_http('https://x/a.svg', body: '<svg></svg>', content_type: 'image/svg+xml')
      2.times { described_class.fetch_img_data('https://x/a.svg') }
      expect(Net::HTTP).to have_received(:get_response).once
    end

    it 'retries a URL whose request failed' do
      stub_http('https://x/a.svg', body: 'nope', status: 500)
      log = logged { 2.times { described_class.fetch_img_data('https://x/a.svg') } }
      expect(log).to match(/nope.*nope/m)
      expect(Net::HTTP).to have_received(:get_response).twice
    end
  end

  describe 'skipping pages a processor has nothing to do with' do
    let(:page_class) { Struct.new(:path, :url_placeholders, :content, :output) }
    let(:processor) do
      define_processor do
        def calls
          @calls ||= []
        end

        def markdown_may_apply?(content)
          content.include?('!')
        end

        def html_may_apply?(html)
          html.include?('<b>')
        end

        def on_handle_markdown(content)
          calls << :markdown
          content.upcase
        end

        def on_handle_html_document(_doc)
          calls << :html
        end
      end.new
    end

    def page(content: '', output: '')
      page_class.new('/site/a.md', { output_ext: '.html' }, content, output)
    end

    after { Jekyll::Spaceship::Manager.class_variable_set(:@@_document, nil) }

    it 'skips the markdown stage, exclusions included, when its check fails' do
      p = page(content: 'plain `code`')
      expect(processor).not_to receive(:pre_exclude)
      processor.dispatch(p, :pages, :pre_render)
      expect([p.content, processor.calls]).to eq(['plain `code`', []])
    end

    it 'runs the markdown stage when its check passes' do
      p = page(content: 'loud!')
      processor.dispatch(p, :pages, :pre_render)
      expect([p.content, processor.calls]).to eq(['LOUD!', [:markdown]])
    end

    it 'does not parse a page whose html fails the check' do
      allow(Jekyll::Spaceship::Manager).to receive(:document).and_call_original
      processor.dispatch(page(output: '<p>x</p>'), :pages, :post_render)
      expect(Jekyll::Spaceship::Manager).not_to have_received(:document)
      expect(processor.calls).to be_empty
    end

    it 'runs the html stage when its check passes' do
      processor.dispatch(page(output: '<p><b>x</b></p>'), :pages, :post_render)
      expect(processor.calls).to eq([:html])
    end

    it 'handles every page by default' do
      plain = define_processor do
        def on_handle_html_document(_doc)
          self.handled = true
        end
      end.new
      plain.dispatch(page(output: '<p>x</p>'), :pages, :post_render)
      expect(plain.handled).to be true
    end

    it 'does not trust the output once another processor changed the page' do
      p = page(output: '<p>x</p>')
      Jekyll::Spaceship::Manager.document(p)
      Jekyll::Spaceship::Manager.touch_document(p)
      processor.dispatch(p, :pages, :post_render)
      expect(processor.calls).to eq([:html])
    end
  end
end
