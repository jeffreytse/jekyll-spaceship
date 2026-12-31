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
      expect(tag).to eq('<img class="c" src="https://x/a.svg" loading="lazy" decoding="async">')
    end

    it 'inlines svg without the xml declaration and comments' do
      body = '<?xml version="1.0"?><!-- c --><svg width="1"></svg>'
      tag = described_class.make_img_tag('type' => 'image/svg+xml', 'body' => body, 'class' => 'c')
      expect(tag).to eq('<svg class="c" width="1"></svg>')
    end

    it 'drops stylesheet imports from an inlined svg, keeping its other styles' do
      body = '<svg><style>@import url("https://cdn.example/fa.css");@import \'x.css\' screen;' \
             'p{color:red}</style><text>@import url(a);</text></svg>'
      tag = described_class.make_img_tag('type' => 'image/svg+xml', 'body' => body, 'class' => '')
      expect(tag).to eq('<svg><style>p{color:red}</style><text>@import url(a);</text></svg>')
    end

    it 'embeds other images as base64 data urls' do
      tag = described_class.make_img_tag('type' => 'image/png', 'body' => 'PNG', 'class' => 'c')
      expect(tag).to include('src="data:image/png;base64, UE5H')
    end

    context 'with a text alternative' do
      def tag(type, body, alt = 'A "flow" & more')
        Nokogiri::HTML5.fragment(
          described_class.make_img_tag('type' => type, 'body' => body, 'class' => 'c', 'alt' => alt)
        ).children.first
      end

      it 'gives an image alt text, lazy loading and async decoding' do
        img = tag('url', 'https://x/a.svg')
        expect([img['alt'], img['loading'], img['decoding']]).to eq(['A "flow" & more', 'lazy', 'async'])
      end

      it 'gives an embedded image the same attributes' do
        expect(tag('image/png', 'PNG')['alt']).to eq('A "flow" & more')
      end

      it 'gives an inline svg the img role and the text as its label' do
        svg = tag('image/svg+xml', '<svg width="1"></svg>')
        expect([svg['role'], svg['aria-label']]).to eq(['img', 'A "flow" & more'])
      end

      it 'keeps the role and label an svg already has' do
        svg = tag('image/svg+xml', '<svg role="graphics-document document" aria-label="Own"></svg>')
        expect([svg['role'], svg['aria-label']]).to eq(['graphics-document document', 'Own'])
      end
    end

    context 'when inlining an svg from elsewhere' do
      def inline(body, extra = {})
        html = described_class.make_img_tag({ 'type' => 'image/svg+xml', 'body' => body, 'class' => 'c' }.merge(extra))
        Nokogiri::HTML5.fragment(html)
      end

      it 'removes scripts' do
        doc = inline('<svg><script>alert(1)</script><g></g></svg>')
        expect([doc.at('script'), doc.at('g')]).to match([nil, be_truthy])
      end

      it 'removes event handler attributes' do
        doc = inline('<svg onload="alert(1)"><rect ONCLICK="alert(2)" width="1"/></svg>')
        expect(doc.to_html).not_to match(/onload|onclick/i)
        expect(doc.at('rect')['width']).to eq('1')
      end

      it 'removes javascript: links, whatever their case and spacing' do
        doc = inline('<svg xmlns:xlink="http://www.w3.org/1999/xlink"><a href=" JavaScript:alert(1)"><text>a</text></a>' \
                     '<a xlink:href="java&#9;script:alert(2)"><text>b</text></a><a href="https://x/"><text>c</text></a></svg>')
        expect(doc.css('a').map { |a| a.attributes.values.map(&:value) }).to eq([[], [], ['https://x/']])
      end

      it 'removes animations that set a link' do
        doc = inline('<svg><a><set attributeName="href" to="javascript:alert(1)"/><text>a</text></a></svg>')
        expect(doc.at('set')).to be_nil
      end

      it 'removes foreignObject' do
        doc = inline('<svg><foreignObject><div>html</div></foreignObject><g></g></svg>')
        expect(doc.at('foreignObject, foreignobject')).to be_nil
      end

      it "keeps foreignObject's html when asked, without its scripts and handlers" do
        doc = inline('<svg><foreignObject><div onclick="x()">label<script>x()</script>' \
                     '<iframe src="https://x/"></iframe></div></foreignObject></svg>', 'foreign_object' => true)
        expect(doc.at('div').text).to eq('label')
        expect(doc.to_html).not_to match(/onclick|script|iframe/)
      end

      it 'leaves a clean svg exactly as it was' do
        body = '<svg width="1"><a href="https://x/"><path d="M0 0"/></a></svg>'
        expect(described_class.make_img_tag('type' => 'image/svg+xml', 'body' => body, 'class' => ''))
          .to eq(body)
      end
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
      expect(Net::HTTP).to have_received(:start).once
    end

    it 'retries a URL whose request failed' do
      stub_http('https://x/a.svg', body: 'nope', status: 500)
      log = logged { 2.times { described_class.fetch_img_data('https://x/a.svg') } }
      expect(log).to match(/nope.*nope/m)
      expect(Net::HTTP).to have_received(:start).twice
    end

    it 'gives up on a slow server: 5 s to connect and 15 s to answer by default' do
      stub_http('https://x/a.svg', body: '<svg></svg>', content_type: 'image/svg+xml')
      described_class.fetch_img_data('https://x/a.svg')
      expect(Net::HTTP).to have_received(:start)
        .with('x', 443, hash_including(use_ssl: true, open_timeout: 5, read_timeout: 15))
    end

    it 'takes the timeouts given' do
      stub_http('http://x/a.svg', body: '<svg></svg>', content_type: 'image/svg+xml')
      described_class.fetch_img_data('http://x/a.svg', 'open' => 1, 'read' => 2)
      expect(Net::HTTP).to have_received(:start)
        .with('x', 80, hash_including(use_ssl: false, open_timeout: 1, read_timeout: 2))
    end

    context 'when a server cannot be reached' do
      before { allow(Net::HTTP).to receive(:start).and_raise(Net::OpenTimeout, 'execution expired') }

      it 'warns once and skips the server for the rest of the build' do
        log = logged do
          %w[a b c].each { |name| expect(described_class.fetch_img_data("https://x/#{name}.svg")).to be_nil }
        end
        expect(Net::HTTP).to have_received(:start).once
        expect(log.lines.size).to eq(1)
        expect(log).to match(/x:443.*execution expired.*skipping/)
      end

      it 'still asks other servers' do
        described_class.fetch_img_data('https://x/a.svg')
        described_class.fetch_img_data('https://y/a.svg')
        expect(Net::HTTP).to have_received(:start).twice
      end

      it 'asks the server again in the next build' do
        described_class.fetch_img_data('https://x/a.svg')
        Jekyll::Site.new(Jekyll.configuration('quiet' => true)) # resets, as a new build does
        described_class.fetch_img_data('https://x/a.svg')
        expect(Net::HTTP).to have_received(:start).twice
      end
    end

    it 'remembers the status of a request the server refused, not of a server error' do
      stub_http('https://x/a.svg', body: 'bad', status: 400)
      stub_http('https://x/b.svg', body: 'down', status: 500)
      logged { %w[a b].each { |name| described_class.fetch_img_data("https://x/#{name}.svg") } }
      expect(%w[a b c].map { |name| described_class.refused_status("https://x/#{name}.svg") }).to eq([400, nil, nil])
    end

    it 'does not skip a server that answered with an error' do
      stub_http('https://x/a.svg', body: 'nope', status: 500)
      stub_http('https://x/b.svg', body: '<svg></svg>', content_type: 'image/svg+xml')
      logged { described_class.fetch_img_data('https://x/a.svg') }
      expect(described_class.fetch_img_data('https://x/b.svg')).not_to be_nil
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
