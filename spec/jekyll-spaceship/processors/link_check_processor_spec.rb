# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::LinkCheckProcessor do
  subject(:processor) { build_processor(described_class, config) }

  let(:config) { {} }

  describe '.config' do
    it 'is off by default and opt-in' do
      expect(Jekyll::Spaceship::Config::DEFAULT_CONFIG['processors'])
        .not_to include('link-check-processor')
    end

    it 'has the documented defaults' do
      expect(described_class.config).to eq(
        'fail' => false, 'exclude' => [], 'anchors' => true, 'images' => true
      )
    end
  end

  describe 'exclude' do
    let(:config) { { 'exclude' => ['^/drafts/', 'example'] } }

    it 'is compiled to regular expressions once' do
      expect(processor.config['exclude']).to eq([%r{^/drafts/}, /example/])
    end
  end

  describe '#process?' do
    it 'runs for the site only, not for each page' do
      processor.instance_variable_set(:@page, Jekyll::Page.allocate)
      expect(processor.process?).to be(false)
      processor.instance_variable_set(:@page, Jekyll::Site.allocate)
      expect(processor.process?).to be(true)
    end
  end

  describe '#resolve' do
    def resolve(href, page = '/docs/guide.html', host: 'example.com')
      processor.resolve(href, page, host: host)
    end

    it 'keeps root-relative paths' do
      expect(resolve('/about.html')).to eq(['/about.html', nil])
    end

    it 'resolves relative paths against the page url' do
      expect(resolve('setup.html')).to eq(['/docs/setup.html', nil])
      expect(resolve('../about.html#team')).to eq(['/about.html', 'team'])
      expect(resolve('./a/./b/../c.html')).to eq(['/docs/a/c.html', nil])
      expect(resolve('..', '/docs/')).to eq(['/', nil])
      expect(resolve('x.html', '/docs/')).to eq(['/docs/x.html', nil])
    end

    it 'gives no path for a link to the same page' do
      expect(resolve('#install')).to eq([nil, 'install'])
      expect(resolve('?q=1#top')).to eq([nil, 'top'])
      expect(resolve('')).to eq([nil, nil])
    end

    it 'drops the query' do
      expect(resolve('/search.html?q=x#results')).to eq(['/search.html', 'results'])
    end

    it 'decodes paths and fragments' do
      expect(resolve('/my%20page.html#caf%C3%A9')).to eq(['/my page.html', 'café'])
    end

    it 'checks absolute urls to the site host' do
      expect(resolve('https://example.com/a.html')).to eq(['/a.html', nil])
      expect(resolve('http://EXAMPLE.com')).to eq(['/', nil])
      expect(resolve('//example.com/b.html')).to eq(['/b.html', nil])
    end

    it 'skips other hosts and schemes' do
      [
        'https://other.com/a.html', '//cdn.other.com/x.js', 'mailto:me@example.com',
        'tel:+123', 'javascript:void(0)', 'data:image/png;base64,AAAA', 'ftp://example.com/a'
      ].each { |href| expect(resolve(href)).to be_nil, href }
    end

    it 'treats absolute urls as external without a site url' do
      expect(resolve('https://example.com/a.html', host: nil)).to be_nil
    end
  end

  describe '#unbased' do
    it 'strips the baseurl' do
      expect(processor.unbased('/blog/a.html', '/blog')).to eq('/a.html')
      expect(processor.unbased('/blog/', '/blog')).to eq('/')
      expect(processor.unbased('/blog', '/blog')).to eq('/')
      expect(processor.unbased('/a.html', '')).to eq('/a.html')
    end

    it 'gives nil for paths outside the baseurl' do
      expect(processor.unbased('/a.html', '/blog')).to be_nil
      expect(processor.unbased('/blogger/a.html', '/blog')).to be_nil
    end
  end

  describe '#lookup' do
    let(:targets) { { '/index.html' => nil, '/about.html' => nil, '/docs/index.html' => nil } }

    it 'finds files the way Jekyll serves them' do
      expect(processor.lookup('/', targets)).to eq('/index.html')
      expect(processor.lookup('/about.html', targets)).to eq('/about.html')
      expect(processor.lookup('/about', targets)).to eq('/about.html')
      expect(processor.lookup('/docs', targets)).to eq('/docs/index.html')
      expect(processor.lookup('/docs/', targets)).to eq('/docs/index.html')
      expect(processor.lookup('/docs/index.html', targets)).to eq('/docs/index.html')
    end

    it 'finds nothing for a missing target' do
      expect(processor.lookup('/missing.html', targets)).to be_nil
      expect(processor.lookup('/about/', targets)).to be_nil
    end
  end

  describe '#anchors' do
    it 'collects ids and named anchors' do
      doc = Jekyll::Spaceship::Html.parse('<h2 id="a">A</h2><a name="b"></a><p id="c">c</p>')
      expect(processor.anchors(doc)).to eq(Set['a', 'b', 'c'])
    end
  end

  describe '#links' do
    let(:html) do
      '<a href=" /a.html ">a</a><a>no href</a><img src="/i.png"><video src="/v.mp4">' \
        '<source src="/s.webm"></video><audio src="/au.mp3"></audio>'
    end

    it 'collects link targets and media sources' do
      doc = Jekyll::Spaceship::Html.parse(html)
      expect(processor.links(doc)).to eq(%w[/a.html /i.png /v.mp4 /s.webm /au.mp3])
    end

    context 'with images: false' do
      let(:config) { { 'images' => false } }

      it 'collects link targets only' do
        doc = Jekyll::Spaceship::Html.parse(html)
        expect(processor.links(doc)).to eq(%w[/a.html])
      end
    end
  end
end
