# frozen_string_literal: true

require 'json'
require 'open3'

RSpec.describe 'SEO (seo-processor)' do
  include SiteHelpers

  SEO_LAYOUT = <<~HTML
    <!DOCTYPE html>
    <html><head><meta charset="utf-8">{% seo %}</head><body>{{ content }}</body></html>
  HTML

  # a theme without {% seo %}
  SEO_PLAIN_LAYOUT = <<~HTML
    <!DOCTYPE html>
    <html><head><meta charset="utf-8"><title>{{ page.title }}</title></head><body>{{ content }}</body></html>
  HTML

  around do |example|
    saved = SeoHelpers.use_spaceship_tag
    example.run
  ensure
    SeoHelpers.restore_tag(saved)
  end

  after { @built&.cleanup }

  # config: the site config, with :processors (seo-processor alone by
  # default), :options (of seo-processor) and :layout
  def build(files, config = {})
    config = config.dup
    spaceship = { 'processors' => config.delete(:processors) || ['seo-processor'] }
    options = config.delete(:options)
    spaceship['seo-processor'] = options if options
    layout = config.delete(:layout) || SEO_LAYOUT
    config = { 'url' => 'https://example.com', 'title' => 'Site', 'time' => '2024-06-01 12:00:00 +0000' }
             .merge(config).merge('jekyll-spaceship' => spaceship)
    @built = build_site({ '_layouts/default.html' => layout }.merge(files), config: config)
  end

  def page(front = {}, body = "Body.\n")
    "---\n#{{ 'layout' => 'default' }.merge(front).map { |k, v| "#{k}: #{v}" }.join("\n")}\n---\n#{body}"
  end

  def head(path)
    @built.html(path).at('head')
  end

  def meta(path, key)
    node = head(path).at("meta[name=\"#{key}\"], meta[property=\"#{key}\"]")
    node && node['content']
  end

  def metas(path, key)
    head(path).css("meta[name=\"#{key}\"], meta[property=\"#{key}\"]").map { |node| node['content'] }
  end

  def json_ld(path)
    JSON.parse(head(path).at('script[type="application/ld+json"]').text)
  end

  describe 'opt-in' do
    it 'writes nothing without seo-processor in the processors list' do
      build({ 'index.md' => page('title' => 'Home') }, processors: ['table-processor'])
      expect(head('index.html').css('meta[property], script')).to be_empty
    end

    it 'says once per build why {% seo %} writes nothing without seo-processor' do
      warnings = []
      allow(Jekyll.logger).to receive(:warn).and_wrap_original do |original, topic, message = nil|
        warnings << message.to_s
        original.call(topic, message)
      end
      build({ 'index.md' => page('title' => 'Home'), 'about.md' => page('title' => 'About') },
            processors: ['table-processor'])
      expect(warnings.grep(/\{% seo %\} writes nothing/).size).to eq(1)
      expect(warnings.grep(/\{% seo %\}/).first).to include('seo-processor')
    end

    it 'writes the tags with {% seo %}' do
      build('index.md' => page('title' => 'Home', 'description' => 'Hi'))
      expect(head('index.html').at('title').text).to eq('Home | Site')
      expect(meta('index.html', 'description')).to eq('Hi')
      expect(json_ld('index.html')['@type']).to eq('WebSite')
    end
  end

  describe '{% seo %} options' do
    it 'leaves out the title with title=false, the canonical with canonical=false' do
      layout = SEO_LAYOUT.sub('{% seo %}', '<title>Mine</title>{% seo title=false canonical=false %}')
      build({ 'about.md' => page('title' => 'About') }, layout: layout)
      expect(head('about.html').css('title').map(&:text)).to eq(['Mine'])
      expect(head('about.html').at('link[rel="canonical"]')).to be_nil
      expect(meta('about.html', 'og:url')).to eq('https://example.com/about.html')
    end

    it 'leaves the tagline out with tagline=false, or the tagline option' do
      build({ 'index.html' => "---\nlayout: default\n---\n" }, 'tagline' => 'To the stars',
            layout: SEO_LAYOUT.sub('{% seo %}', '{% seo tagline=false %}'))
      expect(head('index.html').at('title').text).to eq('Site')
      build({ 'index.html' => "---\nlayout: default\n---\n" }, 'tagline' => 'To the stars', options: { 'tagline' => false })
      expect(head('index.html').at('title').text).to eq('Site')
    end
  end

  describe 'titles' do
    it 'shows the tagline on the home page, without a description' do
      build({ 'index.html' => "---\nlayout: default\n---\n" }, 'tagline' => 'To the stars')
      expect(head('index.html').at('title').text).to eq('Site | To the stars')
    end

    it 'joins with the separator option' do
      build({ 'a.md' => page('title' => 'A', 'title_category' => 'Docs') }, options: { 'separator' => ' · ' })
      expect(head('a.html').at('title').text).to eq('A · Docs · Site')
    end

    it 'strips HTML and Markdown, and escapes the rest' do
      build('a.md' => page('title' => %('<b>Bold</b> & "q" <script>x()</script></title>'),
                           'description' => %('*Big* <i>deal</i> & < more')))
      # a stray closing tag is text, escaped
      expect(head('a.html').css('title').map(&:text)).to eq(['Bold & “q” </title> | Site'])
      expect(head('a.html').css('script').map { |s| s['type'] }).to eq(['application/ld+json'])
      expect(meta('a.html', 'description')).to eq('Big deal & < more')
      expect(@built.output('a.html')).to include('content="Big deal &amp; &lt; more"')
    end
  end

  describe 'descriptions' do
    it 'falls back to the excerpt, cut at about 160 characters at a word' do
      words = Array.new(60) { |i| "word#{i}" }.join(' ')
      build('_posts/2024-01-01-a.md' => page({ 'title' => 'A' }, "#{words}\n\nMore.\n"))
      description = meta('2024/01/01/a.html', 'description')
      expect(description.length).to be <= 161
      expect(description).to end_with('…')
      expect(words).to start_with(description.chomp('…'))
      expect(description.chomp('…')).to match(/\d\z/)
    end

    it 'falls back to the first paragraph of a page, then the site description' do
      build({ 'a.md' => page({ 'title' => 'A' }, "# Heading\n\nFirst *words*.\n"), 'b.md' => page({ 'title' => 'B' }, '') },
            'description' => 'The site')
      expect(meta('a.html', 'description')).to eq('First words.')
      expect(meta('b.html', 'description')).to eq('The site')
    end

    it 'keeps the site description without fallbacks, the length option otherwise' do
      build({ 'a.md' => page({ 'title' => 'A' }, "First words.\n") }, 'description' => 'The site',
            options: { 'fallbacks' => { 'description' => false } })
      expect(meta('a.html', 'description')).to eq('The site')
      build({ 'a.md' => page({ 'title' => 'A' }, "#{'word ' * 40}\n") }, options: { 'description_length' => 60 })
      expect(meta('a.html', 'description').length).to be <= 61
    end
  end

  describe 'images' do
    it 'falls back to the first content image, made absolute' do
      build('docs/a.md' => page({ 'title' => 'A' }, "![x](data:image/png;base64,AA)\n![y](pics/y.png)\n"))
      expect(meta('docs/a.html', 'og:image')).to eq('https://example.com/docs/pics/y.png')
      expect(meta('docs/a.html', 'twitter:card')).to eq('summary_large_image')
    end

    it 'keeps the baseurl of a fallback image once, and gives a protocol-relative one a scheme' do
      build({ 'a.md' => page({ 'title' => 'A' }, "<img class=\"emoji\" src=\"/e.png\"> <img src=\"{{ '/i.png' | relative_url }}\">\n"),
              'b.md' => page({ 'title' => 'B' }, "![x](//cdn.example.com/x.png)\n") },
            'baseurl' => '/blog')
      expect(meta('a.html', 'og:image')).to eq('https://example.com/blog/i.png')
      expect(meta('b.html', 'og:image')).to eq('https://cdn.example.com/x.png')
    end

    it 'has none without fallbacks' do
      build({ 'a.md' => page({ 'title' => 'A' }, "![y](/y.png)\n") }, options: { 'fallbacks' => { 'image' => false } })
      expect(meta('a.html', 'og:image')).to be_nil
      expect(meta('a.html', 'twitter:card')).to eq('summary')
    end

    it 'respects twitter: card: summary_large_image, and summary' do
      build({ 'a.md' => page('title' => 'A', 'image' => '/a.png'),
              'b.md' => page('title' => 'B', 'image' => '/b.png', 'twitter' => '{ card: summary }') },
            'twitter' => { 'username' => 'site', 'card' => 'summary_large_image' })
      expect(meta('a.html', 'twitter:card')).to eq('summary_large_image')
      expect(meta('b.html', 'twitter:card')).to eq('summary')
      expect(meta('a.html', 'twitter:site')).to eq('@site')
    end

    describe 'from artwork' do
      def art(type, seo: true)
        "{ card: { url: /card.#{type.split('/').last}, type: #{type}, width: 1200, height: 630, alt: Card, seo: #{seo} } }"
      end

      it 'falls back last to an artwork for SEO, with its size and alt' do
        build('a.md' => page('title' => 'A', 'artwork' => art('image/png')))
        expect(meta('a.html', 'og:image')).to eq('https://example.com/card.png')
        expect([meta('a.html', 'og:image:width'), meta('a.html', 'og:image:height'), meta('a.html', 'og:image:alt')])
          .to eq(%w[1200 630 Card])
        expect(meta('a.html', 'twitter:image')).to eq('https://example.com/card.png')
        expect(meta('a.html', 'twitter:card')).to eq('summary_large_image')
      end

      it 'comes after the front matter and content images' do
        build('a.md' => page({ 'title' => 'A', 'artwork' => art('image/png') }, "![y](/y.png)\n"),
              'b.md' => page('title' => 'B', 'image' => '/b.png', 'artwork' => art('image/png')))
        expect(meta('a.html', 'og:image')).to eq('https://example.com/y.png')
        expect(meta('b.html', 'og:image')).to eq('https://example.com/b.png')
      end

      it 'is never an SVG, nor an artwork not for SEO' do
        build('a.md' => page('title' => 'A', 'artwork' => art('image/svg+xml')),
              'b.md' => page('title' => 'B', 'artwork' => art('image/png', seo: false)))
        expect(meta('a.html', 'og:image')).to be_nil
        expect(meta('b.html', 'og:image')).to be_nil
      end
    end

    it 'is an ImageObject with its details' do
      build('a.md' => page('title' => 'A', 'image' => '{ path: /a.png, width: 10, alt: Alt }'))
      expect(json_ld('a.html')['image']).to eq('url' => 'https://example.com/a.png', 'width' => 10, 'alt' => 'Alt',
                                               '@type' => 'ImageObject')
    end
  end

  describe 'JSON-LD' do
    it 'types posts BlogPosting, documents and dated pages WebPage, the home page WebSite' do
      build({ 'index.md' => page('title' => 'Home'), '_posts/2024-01-01-p.md' => page('title' => 'P'),
              '_docs/d.md' => page('title' => 'D'), 'e.md' => page('title' => 'E', 'date' => '2024-01-02 00:00:00 +00:00'),
              'about.md' => page('title' => 'About', 'permalink' => '/about/') },
            'collections' => { 'docs' => { 'output' => true } })
      types = %w[index.html 2024/01/01/p.html docs/d.html e.html about/index.html].map { |p| json_ld(p)['@type'] }
      expect(types).to eq(%w[WebSite BlogPosting WebPage WebPage WebPage])
      expect(meta('e.html', 'og:type')).to eq('website')
      expect(json_ld('e.html')['datePublished']).to start_with('2024-01-0')
      expect(meta('2024/01/01/p.html', 'og:type')).to eq('article')
      expect(json_ld('docs/d.html')).not_to have_key('datePublished')
    end

    it 'takes the type of seo: type:' do
      build('e.md' => page('title' => 'E', 'date' => '2024-01-02 00:00:00 +00:00', 'seo' => '{ type: Article }'))
      expect(json_ld('e.html')['@type']).to eq('Article')
      expect(meta('e.html', 'og:type')).to eq('article')
      expect(json_ld('e.html')['mainEntityOfPage']).to eq('@type' => 'WebPage', '@id' => 'https://example.com/e.html')
    end

    it 'is valid JSON that never ends its script' do
      build('a.md' => page('title' => 'A', 'author' => '"\\"</script><!-- & \\u2028"'))
      script = head('a.html').at('script[type="application/ld+json"]').text
      expect(script).not_to include('</')
      expect(script).not_to include('<!--')
      expect(JSON.parse(script)['author']['name']).to eq(%("</script><!-- & \u2028))
    end
  end

  describe 'canonical URLs' do
    it 'has no double slash when url ends in /' do
      build({ 'a.md' => page('title' => 'A') }, 'url' => 'https://example.com/')
      expect(head('a.html').at('link[rel="canonical"]')['href']).to eq('https://example.com/a.html')
    end

    it 'drops .html with canonical: { drop_html: true }, in the sitemap too' do
      build({ 'a.md' => page('title' => 'A'), 'docs/index.md' => page('title' => 'Docs') },
            processors: %w[seo-processor sitemap-processor], options: { 'canonical' => { 'drop_html' => true } })
      expect(head('a.html').at('link[rel="canonical"]')['href']).to eq('https://example.com/a')
      expect(head('docs/index.html').at('link[rel="canonical"]')['href']).to eq('https://example.com/docs/')
      expect(@built.output('sitemap.xml')).to include('<loc>https://example.com/a</loc>')
    end

    it 'makes a relative canonical_url absolute, with the baseurl once' do
      build({ 'a.md' => page('title' => 'A', 'canonical_url' => '/b/'), 'c.md' => page('title' => 'C', 'canonical_url' => '/x/c/') },
            'baseurl' => '/x')
      expect(head('a.html').at('link[rel="canonical"]')['href']).to eq('https://example.com/x/b/')
      expect(head('c.html').at('link[rel="canonical"]')['href']).to eq('https://example.com/x/c/')
    end
  end

  describe 'hreflang' do
    it "links a page's translations, itself included" do
      build('en.md' => page('title' => 'Hi', 'ref' => 'hi', 'lang' => 'en'),
            'fr.md' => page('title' => 'Salut', 'ref' => 'hi', 'lang' => 'fr'),
            'solo.md' => page('title' => 'Solo', 'ref' => 'solo', 'lang' => 'en'))
      links = head('fr.html').css('link[hreflang]').map { |l| [l['hreflang'], l['href']] }
      expect(links).to eq([%w[en https://example.com/en.html], %w[fr https://example.com/fr.html]])
      expect(head('solo.html').css('link[hreflang]')).to be_empty
    end

    it 'has none without hreflang or a site url' do
      files = { 'en.md' => page('ref' => 'x', 'lang' => 'en'), 'fr.md' => page('ref' => 'x', 'lang' => 'fr') }
      build(files, options: { 'hreflang' => false })
      expect(head('fr.html').css('link[hreflang]')).to be_empty
      build(files, 'url' => nil)
      expect(head('fr.html').css('link[hreflang]')).to be_empty
    end
  end

  describe 'filling the <head>' do
    it 'gives a theme without {% seo %} every tag it is missing' do
      build({ 'a.md' => page('title' => 'A', 'description' => 'D') }, layout: SEO_PLAIN_LAYOUT)
      expect(head('a.html').css('title').map(&:text)).to eq(['A'])
      expect(meta('a.html', 'description')).to eq('D')
      expect(meta('a.html', 'og:title')).to eq('A')
      expect(head('a.html').at('link[rel="canonical"]')['href']).to eq('https://example.com/a.html')
      expect(json_ld('a.html')['headline']).to eq('A')
    end

    it "never changes the theme's tags, and adds what they leave out" do
      theme = '<meta property="og:description" content="Theme"><meta name="description" content="Theme">' \
              '<meta property="og:image" content="https://example.com/theme.png">' \
              '<script type="application/ld+json">{"@type":"Thing"}</script>'
      build({ 'a.md' => page('title' => 'A', 'description' => 'D',
                             'image' => '{ path: /a.png, width: 10, height: 20, alt: Alt }') },
            layout: SEO_PLAIN_LAYOUT.sub('</head>', "#{theme}</head>"))
      expect(metas('a.html', 'description')).to eq(['Theme'])
      expect(metas('a.html', 'og:description')).to eq(['Theme'])
      expect(metas('a.html', 'twitter:description')).to eq(['D'])
      expect(head('a.html').at('meta[name="twitter:description"]')['property']).to be_nil
      expect(metas('a.html', 'og:image')).to eq(['https://example.com/theme.png'])
      expect(metas('a.html', 'og:image:width')).to be_empty
      expect(head('a.html').css('script[type="application/ld+json"]').size).to eq(1)
    end

    it 'removes exact duplicates only' do
      twice = '<meta name="robots" content="index"><meta name="robots" content="index"><meta name="robots" content="follow">'
      build({ 'a.md' => page('title' => 'A') }, layout: SEO_LAYOUT.sub('</head>', "#{twice}</head>"))
      expect(metas('a.html', 'robots')).to eq(%w[index follow])
      expect(head('a.html').css('meta[name="generator"]').size).to eq(1)
    end

    it 'adds nothing to what {% seo %} wrote' do
      build('a.md' => page('title' => 'A', 'description' => 'D'))
      expect(head('a.html').to_html).to eq(Nokogiri::HTML5(@built.output('a.html')).at('head').to_html)
      expect(@built.output('a.html')).to include('<!-- End SEO tags (jekyll-spaceship) --></head>')
    end

    it 'adds nothing with inject: false' do
      build({ 'a.md' => page('title' => 'A', 'description' => 'D') }, layout: SEO_PLAIN_LAYOUT,
                                                                       options: { 'inject' => false })
      expect(head('a.html').css('meta[property], meta[name="description"], link')).to be_empty
    end

    it 'leaves redirects, pages without a <head> and opted-out pages alone' do
      build('r.md' => page('redirect_to' => 'https://example.com/'),
            'bare.html' => "---\n---\n<p>Bare</p>",
            'off.md' => page('title' => 'Off', 'jekyll-spaceship' => 'false'),
            '_layouts/plain.html' => SEO_PLAIN_LAYOUT, 'p.md' => page('layout' => 'plain', 'title' => 'P'),
            'q.md' => page('layout' => 'plain', 'title' => 'Q', 'redirect_to' => '/p.html'))
      expect(@built.output('bare.html')).to eq('<p>Bare</p>')
      expect(head('q.html').css('meta[property]')).to be_empty
      expect(head('p.html').css('meta[property]')).not_to be_empty
    end
  end

  describe 'fediverse:creator' do
    it "takes the author's fediverse handle, adding a missing @" do
      build('_data/authors.yml' => "ann:\n  name: Ann\n  fediverse: ann@mastodon.social\n",
            'a.md' => page('title' => 'A', 'author' => 'ann'),
            'b.md' => page('title' => 'B', 'author' => '{ name: Bob, fediverse: "@bob@fosstodon.org" }'))
      expect(meta('a.html', 'fediverse:creator')).to eq('@ann@mastodon.social')
      expect(meta('b.html', 'fediverse:creator')).to eq('@bob@fosstodon.org')
    end

    it "falls back to the site's social: fediverse:, and has none without one" do
      build({ 'a.md' => page('title' => 'A'), 'b.md' => page('title' => 'B', 'author' => '{ name: Bob, fediverse: bob@x.org }') },
            'social' => { 'fediverse' => '@site@example.social' })
      expect(meta('a.html', 'fediverse:creator')).to eq('@site@example.social')
      expect(meta('b.html', 'fediverse:creator')).to eq('@bob@x.org')
      build('a.md' => page('title' => 'A'))
      expect(meta('a.html', 'fediverse:creator')).to be_nil
    end

    it 'warns once of a handle that is not @user@domain, and writes none' do
      log = logged(:warn) do
        build({ 'a.md' => page('title' => 'A'), 'b.md' => page('title' => 'B') },
              'social' => { 'fediverse' => 'https://mastodon.social/@site' })
      end
      expect(meta('a.html', 'fediverse:creator')).to be_nil
      expect(log.scan('fediverse handle').size).to eq(1)
      expect(log).to include('@user@domain')
    end

    it "fills it into a theme's <head> without one, and keeps the theme's" do
      own = '<meta name="fediverse:creator" content="@own@x.org">'
      build({ 'a.md' => page('title' => 'A'), '_layouts/own.html' => SEO_PLAIN_LAYOUT.sub('</head>', "#{own}</head>"),
              'b.md' => page('title' => 'B', 'layout' => 'own') },
            'social' => { 'fediverse' => 'site@example.social' }, layout: SEO_PLAIN_LAYOUT)
      expect(metas('a.html', 'fediverse:creator')).to eq(['@site@example.social'])
      expect(metas('b.html', 'fediverse:creator')).to eq(['@own@x.org'])
    end
  end

  describe 'og:video' do
    it 'writes a video URL, its secure URL and its type, made absolute' do
      build('docs/a.md' => page('title' => 'A', 'video' => 'clips/a.mp4'),
            'b.md' => page('title' => 'B', 'video' => 'http://cdn.example.org/b.webm?x=1'))
      expect(meta('docs/a.html', 'og:video')).to eq('https://example.com/docs/clips/a.mp4')
      expect(meta('docs/a.html', 'og:video:secure_url')).to eq('https://example.com/docs/clips/a.mp4')
      expect(meta('docs/a.html', 'og:video:type')).to eq('video/mp4')
      expect(meta('b.html', 'og:video')).to eq('http://cdn.example.org/b.webm?x=1')
      expect(meta('b.html', 'og:video:secure_url')).to be_nil
      expect(meta('b.html', 'og:video:type')).to eq('video/webm')
    end

    it 'takes a map of url, secure_url, type, width and height' do
      build('a.md' => page('title' => 'A', 'video' => '{ url: /v/a.ogv, secure_url: "https://s.example.com/a", ' \
                                                       'type: video/x-own, width: 640, height: 360 }'))
      expect(%w[og:video og:video:secure_url og:video:type og:video:width og:video:height].map { |k| meta('a.html', k) })
        .to eq(%w[https://example.com/v/a.ogv https://s.example.com/a video/x-own 640 360])
      build('a.md' => page('title' => 'A', 'video' => '{ url: /v/a.ogg }'))
      expect(meta('a.html', 'og:video:type')).to eq('video/ogg')
    end

    it 'is a VideoObject in the JSON-LD, with the title, description, image and date' do
      build('_posts/2024-01-01-p.md' => page('title' => 'P', 'description' => 'D', 'image' => '/p.png',
                                             'video' => '{ url: /p.mp4, width: 640, height: 360 }'))
      expect(json_ld('2024/01/01/p.html')['video']).to eq(
        '@type' => 'VideoObject', 'contentUrl' => 'https://example.com/p.mp4', 'name' => 'P', 'description' => 'D',
        'thumbnailUrl' => 'https://example.com/p.png', 'uploadDate' => json_ld('2024/01/01/p.html')['datePublished'],
        'encodingFormat' => 'video/mp4', 'width' => 640, 'height' => 360
      )
      expect(json_ld('2024/01/01/p.html')['video']['uploadDate']).to start_with('2024-01-01')
    end

    it 'has none without a video, and a theme with its own og:video gets none of the details' do
      own = '<meta property="og:video" content="https://example.com/own.mp4">'
      build({ 'a.md' => page('title' => 'A'), '_layouts/own.html' => SEO_PLAIN_LAYOUT.sub('</head>', "#{own}</head>"),
              'b.md' => page('title' => 'B', 'layout' => 'own', 'video' => '/b.mp4') })
      expect(meta('a.html', 'og:video')).to be_nil
      expect(json_ld('a.html')).not_to have_key('video')
      expect(metas('b.html', 'og:video')).to eq(['https://example.com/own.mp4'])
      expect(metas('b.html', 'og:video:type')).to be_empty
    end
  end

  describe 'author details in the JSON-LD' do
    it 'passes the schema.org attributes of the author through, and drops the rest' do
      authors = <<~YAML
        ann:
          name: Ann
          url: https://ann.example.com/
          twitter: ann
          image: /img/ann.png
          email: ann@example.com
          job_title: Writer
          description: Writes *things*
          affiliation: Spaceship Inc
          links: [https://github.com/ann, https://ann.social/@ann]
          shoe_size: 38
        org:
          name: Spaceship Inc
          type: Organization
          social:
            links: [https://github.com/spaceship]
      YAML
      build('_data/authors.yml' => authors, 'a.md' => page('title' => 'A', 'author' => 'ann'),
            'o.md' => page('title' => 'O', 'author' => 'org'), 'p.md' => page('title' => 'P', 'author' => 'Pat'))
      expect(json_ld('a.html')['author']).to eq(
        '@type' => 'Person', 'name' => 'Ann', 'url' => 'https://ann.example.com/',
        'image' => 'https://example.com/img/ann.png', 'email' => 'ann@example.com', 'jobTitle' => 'Writer',
        'description' => 'Writes things', 'affiliation' => { '@type' => 'Organization', 'name' => 'Spaceship Inc' },
        'sameAs' => ['https://github.com/ann', 'https://ann.social/@ann']
      )
      expect(json_ld('o.html')['author']).to eq('@type' => 'Organization', 'name' => 'Spaceship Inc',
                                                'sameAs' => ['https://github.com/spaceship'])
      expect(json_ld('p.html')['author']).to eq('@type' => 'Person', 'name' => 'Pat')
    end

    it 'takes a single link as a list, and jobTitle as written' do
      build('a.md' => page('title' => 'A', 'author' => '{ name: Ann, links: "https://ann.example.com/", jobTitle: Pilot }'))
      expect(json_ld('a.html')['author']).to include('sameAs' => ['https://ann.example.com/'], 'jobTitle' => 'Pilot')
    end
  end

  describe 'settings' do
    it 'warns once per build of an unknown or bad option, naming _config.yml' do
      log = logged(:warn) do
        build({ 'a.md' => page('title' => 'A'), 'b.md' => page('title' => 'B') },
              options: { 'bogus' => 1, 'separator' => 3, 'canonical' => { 'drop' => true }, 'description_length' => 5 })
      end
      expect(log.scan('unknown option `bogus` is ignored').size).to eq(1)
      expect(log).to include('_config.yml (jekyll-spaceship: seo-processor)')
      expect(log).to include('separator must be text')
      expect(log).to include('canonical: unknown option `drop`')
      expect(log).to include('description_length must be a number')
      expect(head('a.html').at('title').text).to eq('A | Site')
    end

    it 'warns of a map that is not one, and a flag that is not true or false' do
      log = logged(:warn) { build({ 'a.md' => page('title' => 'A') }, options: { 'fallbacks' => 'no', 'inject' => 'yes' }) }
      expect(log).to include('fallbacks must be a map')
      expect(log).to include('inject must be true or false')
    end
  end

  describe 'pagination' do
    def posts(count)
      (1..count).to_h { |n| [format('_posts/2024-01-%02d-post-%d.md', n, n), "---\ntitle: Post #{n}\n---\nText.\n"] }
    end

    it "numbers the title of later pages once, and links them with pagination's URLs" do
      build(posts(3).merge('index.md' => page({ 'title' => 'Blog', 'paginate' => "\n  per_page: 1" }, '')),
            processors: %w[seo-processor paginate-processor], 'permalink' => 'pretty')
      expect(head('page/2/index.html').at('title').text).to eq('Blog - page 2 | Site')
      links = head('page/2/index.html').css('link[rel="prev"], link[rel="next"]').map { |l| [l['rel'], l['href']] }
      expect(links).to eq([%w[prev https://example.com/], %w[next https://example.com/page/3/]])
      expect(head('page/2/index.html').at('link[rel="canonical"]')['href']).to eq('https://example.com/page/2/')
    end
  end

  describe 'the build cache' do
    it 'follows changes of front matter and of other pages' do
      allow(Jekyll::Cache).to receive(:clear_if_config_changed) if defined?(Jekyll::Cache)
      build('en.md' => page('title' => 'Hi', 'ref' => 'hi', 'lang' => 'en'), 'fr.md' => page('title' => 'Salut'))
      expect(head('en.html').css('link[hreflang]')).to be_empty
      File.write(File.join(@built.dir, 'fr.md'), page('title' => 'Salut', 'ref' => 'hi', 'lang' => 'fr'))
      File.write(File.join(@built.dir, 'en.md'), page('title' => 'Hi', 'ref' => 'hi', 'lang' => 'en', 'image' => '/i.png'))
      @built.site.process
      expect(head('en.html').css('link[hreflang]').size).to eq(2)
      expect(meta('en.html', 'og:image')).to eq('https://example.com/i.png')
    end

    it 'starts each build clean, and lets a written site go' do
      build('a.md' => page('title' => 'A'))
      site = @built.site
      expect(Jekyll::Spaceship::Seo.builds).not_to have_key(site)
      Jekyll::Spaceship::Seo.build(site)
      site.reset
      expect(Jekyll::Spaceship::Seo.builds).not_to have_key(site)
    end

    it 'builds a few thousand pages in time' do
      files = (1..3000).to_h { |n| ["p/#{n}.md", page({ 'title' => "Page #{n}" }, "Text #{n}.\n")] }
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      build(files, layout: SEO_PLAIN_LAYOUT)
      elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
      expect(meta('p/3000.html', 'description')).to eq('Text 3000.')
      expect(elapsed).to be < 60
    end
  end

  describe 'with jekyll-seo-tag loaded' do
    let(:stub_tag) do
      Class.new(Liquid::Tag) do
        def render(_context)
          '<title>Stub</title><meta name="description" content="Stub"><meta property="og:title" content="Stub">'
        end
      end
    end

    before do
      stub_const('Jekyll::SeoTag', stub_tag)
      Liquid::Template.register_tag('seo', stub_tag)
      Jekyll::Spaceship::Seo.stepped_aside = nil
    end

    it 'leaves {% seo %} to it, adds only the tags it left out, and says once how to switch' do
      log = logged(:info) do
        build('a.md' => page('title' => 'A', 'description' => 'D', 'ref' => 'a', 'lang' => 'en'),
              'b.md' => page('title' => 'B', 'ref' => 'a', 'lang' => 'fr'))
      end
      head = head('a.html')
      expect(head.css('title').map(&:text)).to eq(['Stub'])
      expect(metas('a.html', 'description')).to eq(['Stub'])
      expect(metas('a.html', 'og:title')).to eq(['Stub'])
      expect(head.css('link[hreflang]').size).to eq(2)
      expect(head.at('link[rel="canonical"]')['href']).to eq('https://example.com/a.html')
      expect(log.scan('jekyll-seo-tag is loaded').size).to eq(1)
      expect(log).to include('remove jekyll-seo-tag from your Gemfile')
    end
  end

  it 'steps aside for the real jekyll-seo-tag, adding only what it leaves out' do
    script = <<~RUBY
      require 'jekyll'
      require 'jekyll-seo-tag'
      require 'jekyll-spaceship'
      require 'tmpdir'
      def build(processors, seo = '{% seo %}')
        Dir.mktmpdir do |dir|
          Dir.mkdir(File.join(dir, '_layouts'))
          File.write(File.join(dir, '_layouts', 'default.html'), "<html><head>\#{seo}</head><body>{{ content }}</body></html>")
          File.write(File.join(dir, 'en.md'), "---\\nlayout: default\\ntitle: Hi\\nref: hi\\nlang: en\\n---\\nHi\\n")
          File.write(File.join(dir, 'fr.md'), "---\\nlayout: default\\ntitle: Salut\\nref: hi\\nlang: fr\\n---\\nSalut\\n")
          site = Jekyll::Site.new(Jekyll.configuration('source' => dir, 'destination' => File.join(dir, '_site'),
            'url' => 'https://example.com', 'title' => 'Site', 'quiet' => true,
            'jekyll-spaceship' => { 'processors' => processors }))
          site.process
          File.read(File.join(dir, '_site', 'en.html'))
        end
      end
      puts "OUT:" + build(['table-processor']).inspect
      puts "OUT:" + build(['seo-processor']).inspect
      puts "OUT:" + build(['seo-processor'], '<title>Own</title>{% seo title=false canonical=false %}').inspect
    RUBY
    out, err, status = Open3.capture3('ruby', '-I', File.expand_path('../../lib', __dir__), '-e', script)
    expect(status).to be_success, err
    lines = out.lines.select { |line| line.start_with?('OUT:') }
    alone, together, options = lines.map { |line| Nokogiri::HTML5(line.delete_prefix('OUT:').strip.undump).at('head') }
    expect(together.to_html).to include('Begin Jekyll SEO tag')
    original = alone.element_children.map(&:to_html)
    # jekyll-seo-tag's tags, unchanged and in place, then what it left out
    expect(together.element_children.map(&:to_html).first(original.size)).to eq(original)
    added = together.element_children.drop(original.size)
    # the description it has none of (the first paragraph), the hreflang links
    expect(added.map { |node| [node.name, node['name'] || node['hreflang'], node['content']] })
      .to eq([%w[meta description Hi], ['meta', 'twitter:description', 'Hi'], ['link', 'en', nil], ['link', 'fr', nil]])
    expect(added[1]['property']).to eq('og:description')
    # its title=false and canonical=false hold
    expect(options.css('title').map(&:text)).to eq(['Own'])
    expect(options.at('link[rel="canonical"]')).to be_nil
  end
end
