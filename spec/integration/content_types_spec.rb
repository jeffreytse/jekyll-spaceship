# frozen_string_literal: true

RSpec.describe 'building a site with the default config' do
  include SiteHelpers

  CONTENT_TYPES_QUIET_BODY = "<p>Just text &amp; <a href=\"/x?a=1&amp;b=2\">a link</a></p>\n"

  before(:all) do
    @built = build_site(
      {
        '_config.yml' => "collections:\n  recipes:\n    output: true\n",
        'index.md' => <<~MD,
          ---
          layout: default
          title: Home
          ---
          Hello :smile: and $x^2$

          | a | b |
          |---|---|
          | 1 | 2 |
        MD
        '_posts/2024-01-01-hello.md' => <<~MD,
          ---
          layout: default
          title: Hello
          ---
          First :smile: paragraph

          | a | b |
          |---|---|
          | 1 ||
        MD
        'excerpts.html' => "---\n---\n<div id=\"excerpt\">{{ site.posts.first.excerpt }}</div>\n",
        '_recipes/pie.md' => "---\nlayout: default\n---\nPie :tada:\n",
        'bare.md' => "---\n---\nBare :tada: page\n",
        'quiet.html' => "---\nlayout: default\ntitle: Quiet\n---\n#{CONTENT_TYPES_QUIET_BODY}",
        'blocks.html' => <<~HTML,
          ---
          layout: default
          ---
          <script type="text/markdown">
          **bold** :smile:
          </script>
        HTML
        'style.scss' => "---\n---\n/* :smile: | a | b | */\nbody { color: red; }\n",
        'data.json' => "---\n---\n{\"text\": \":smile: $x$ | a |\"}\n"
      }
    )
  end

  after(:all) { @built.cleanup }

  describe 'pages' do
    it 'replaces emoji' do
      expect(@built.html('index.html').at('main, body').css('img.emoji').size).to eq(1)
    end

    it 'renders tables' do
      expect(@built.html('index.html').at('table td').text).to eq('1')
    end

    it 'injects mathjax into the head' do
      expect(@built.html('index.html').at('head').inner_html).to include('MathJax=')
    end
  end

  describe 'posts' do
    let(:post) { @built.html('2024/01/01/hello.html') }

    it 'replaces emoji' do
      expect(post.css('img.emoji').map { |i| i['alt'] }).to eq([':smile:'])
    end

    it 'applies table extensions such as colspan' do
      expect(post.at('tbody td')['colspan']).to eq('2')
    end

    it 'exposes a processed excerpt' do
      excerpt = @built.html('excerpts.html').at('#excerpt')
      expect(excerpt.at('img.emoji')['alt']).to eq(':smile:')
    end

    it 'keeps the excerpt as html markup' do
      excerpt = @built.html('excerpts.html').at('#excerpt')
      expect(excerpt.at('p')).not_to be_nil
    end
  end

  describe 'collection documents' do
    it 'replaces emoji' do
      expect(@built.html('recipes/pie.html').at('img.emoji')['alt']).to eq(':tada:')
    end
  end

  describe 'pages without layout' do
    it 'are processed' do
      expect(@built.output('bare.html')).to include('class="emoji"')
    end

    it 'stay html fragments' do
      expect(@built.output('bare.html')).not_to match(/<html|<body|<!DOCTYPE/i)
    end
  end

  describe 'pages with nothing to process' do
    it 'are byte-identical to the output of Jekyll' do
      expected = "<!DOCTYPE html>\n<html><head><title>Quiet</title></head>\n" \
                 "<body>#{CONTENT_TYPES_QUIET_BODY}</body></html>\n"
      expect(@built.output('quiet.html')).to eq(expected)
    end
  end

  describe 'markdown html blocks' do
    let(:page) { @built.html('blocks.html') }

    it 'convert their markdown' do
      expect(page.at('body strong').text).to eq('bold')
    end

    it 'run the html processors on the converted markdown' do
      expect(page.at('body img.emoji')['alt']).to eq(':smile:')
    end

    it 'replace the script element' do
      expect(page.at('script[type="text/markdown"]')).to be_nil
    end
  end

  describe 'non html output' do
    it 'leaves stylesheets untouched' do
      css = @built.output('style.css')
      expect(css).to include(':smile: | a | b |')
      expect(css).not_to include('<img')
    end

    it 'leaves json untouched' do
      expect(@built.output('data.json')).to eq("{\"text\": \":smile: $x$ | a |\"}\n")
    end
  end
end
