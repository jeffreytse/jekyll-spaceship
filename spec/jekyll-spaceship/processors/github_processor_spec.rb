# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::GithubProcessor do
  let(:sha) { 'a1b2c3d4e5f60718293a4b5c6d7e8f9012345678' }

  subject(:processor) { build_processor(described_class, 'repository' => 'octo/repo') }

  def render(body, using: processor)
    process_html(using, body).at('body')
  end

  def links(body, using: processor)
    render(body, using: using).css('a').map { |a| [a.text, a['href'], a['class']] }
  end

  def link(href, text, klass = 'github-reference')
    [text, href, klass]
  end

  it 'is not enabled by default' do
    expect(Jekyll::Spaceship::Config::DEFAULT_CONFIG['processors']).not_to include('github-processor')
  end

  describe 'issues' do
    it 'links #123 to an issue of the repository' do
      expect(links('<p>Fixes #123 today</p>'))
        .to eq([link('https://github.com/octo/repo/issues/123', '#123')])
    end

    it 'keeps the surrounding text' do
      expect(render('<p>Fixes #123 today</p>').at('p').text).to eq('Fixes #123 today')
    end

    it 'links owner/repo#45 to that repository' do
      expect(links('<p>See jekyll/jekyll#45.</p>'))
        .to eq([link('https://github.com/jekyll/jekyll/issues/45', 'jekyll/jekyll#45')])
    end

    it 'links references between punctuation' do
      expect(links('<p>(#12), #13. #14, "#15"</p>').map(&:first)).to eq(%w[#12 #13 #14 #15])
    end

    it 'leaves # after a word alone' do
      expect(links('<p>foo#12 C#12 a/#12</p>')).to be_empty
    end

    it 'leaves anchors, colours and numbers followed by letters alone' do
      expect(links('<p>Go to #section, use #fff or #123abc and #0 or #12-x</p>')).to be_empty
    end

    it 'links #123 in a heading without changing its id' do
      doc = render('<h2 id="fix-12">Fix #12</h2>')
      expect(doc.at('h2')['id']).to eq('fix-12')
      expect(doc.at('h2 a')['href']).to eq('https://github.com/octo/repo/issues/12')
    end

    it 'leaves #123 alone without a repository' do
      expect(links('<p>Fixes #123</p>', using: build_processor(described_class))).to be_empty
    end

    it 'still links owner/repo#45 without a repository' do
      expect(links('<p>a/b#45</p>', using: build_processor(described_class)))
        .to eq([link('https://github.com/a/b/issues/45', 'a/b#45')])
    end

    it 'can be turned off' do
      off = build_processor(described_class, 'repository' => 'octo/repo', 'issues' => false)
      expect(links('<p>#1 a/b#2 @octocat</p>', using: off).map(&:first)).to eq(['@octocat'])
    end
  end

  describe 'mentions' do
    it 'links @user to the profile' do
      expect(links('<p>Thanks @octo-cat!</p>'))
        .to eq([link('https://github.com/octo-cat', '@octo-cat', 'user-mention')])
    end

    it 'links mentions without a repository' do
      expect(links('<p>@octocat</p>', using: build_processor(described_class)).map(&:first))
        .to eq(['@octocat'])
    end

    it 'leaves email addresses alone' do
      expect(links('<p>mail me@example.com or a.b@c.io</p>')).to be_empty
    end

    it 'leaves names GitHub does not allow alone' do
      long = 'a' * 40
      expect(links("<p>@-x @x- @a--b @#{long} @a_b @x/y path/@x</p>")).to be_empty
    end

    it 'accepts a 39 character name' do
      name = 'a' * 39
      expect(links("<p>@#{name}</p>").map(&:first)).to eq(["@#{name}"])
    end

    it 'can be turned off' do
      off = build_processor(described_class, 'repository' => 'octo/repo', 'mentions' => false)
      expect(links('<p>@octocat #1</p>', using: off).map(&:first)).to eq(['#1'])
    end
  end

  describe 'commits' do
    it 'links a full SHA with a 7 character text' do
      expect(links("<p>In #{sha}.</p>"))
        .to eq([link("https://github.com/octo/repo/commit/#{sha}", 'a1b2c3d')])
    end

    it 'links a short SHA' do
      expect(links('<p>see 1a2b3c4</p>'))
        .to eq([link('https://github.com/octo/repo/commit/1a2b3c4', '1a2b3c4')])
    end

    it 'links owner/repo@sha' do
      expect(links("<p>jekyll/jekyll@#{sha}</p>"))
        .to eq([link("https://github.com/jekyll/jekyll/commit/#{sha}", 'jekyll/jekyll@a1b2c3d')])
    end

    it 'leaves words, numbers and other hex alone' do
      html = '<p>deadbeef effaced 1234567 20240101 ab12 ABC1234D ' \
             '0x1a2b3c4d #a1b2c3 v1-g1a2b3c4 1a2b3c4x 123e4567-e89b-12d3</p>'
      expect(links(html)).to be_empty
    end

    it 'leaves SHAs longer than 40 characters alone' do
      expect(links("<p>#{sha}a</p>")).to be_empty
    end

    it 'leaves SHAs alone without a repository' do
      expect(links('<p>1a2b3c4</p>', using: build_processor(described_class))).to be_empty
    end

    it 'can be turned off' do
      off = build_processor(described_class, 'repository' => 'octo/repo', 'commits' => false)
      expect(links('<p>1a2b3c4 a/b@1a2b3c4 #1</p>', using: off).map(&:first)).to eq(['#1'])
    end
  end

  describe 'where references are left alone' do
    %w[a code pre kbd samp script style textarea].each do |tag|
      it "inside <#{tag}>" do
        doc = render("<#{tag}>#12 @octocat 1a2b3c4</#{tag}>")
        expect(doc.css('a').size).to eq(tag == 'a' ? 1 : 0)
        expect(doc.at(tag).text).to eq('#12 @octocat 1a2b3c4')
      end
    end

    it 'inside nested elements of a link or code block' do
      expect(links('<pre><code><span>#12</span></code></pre>')).to eq([])
      expect(render('<a href="/x"><em>#12</em></a>').css('a').size).to eq(1)
    end

    it 'inside svg and math' do
      expect(links('<svg><text>#12</text></svg><math><mi>#12</mi></math>')).to be_empty
    end

    it 'in attributes' do
      doc = render('<p title="#12 @octocat"><img alt="#12"></p>')
      expect(doc.css('a')).to be_empty
      expect(doc.at('p')['title']).to eq('#12 @octocat')
    end
  end

  describe 'escaping' do
    it 'escapes the text around references' do
      doc = render('<p>&lt;b&gt;#1&lt;/b&gt; &amp; @x</p>')
      expect(doc.at('b')).to be_nil
      expect(doc.at('p').text).to eq('<b>#1</b> & @x')
      expect(doc.css('a').map(&:text)).to eq(%w[#1 @x])
    end

    it 'escapes the configured base url and repository' do
      evil = build_processor(described_class,
                             'repository' => 'a/b', 'base_url' => 'https://x.test/"><script>')
      doc = render('<p>#1</p>', using: evil)
      expect(doc.at('script')).to be_nil
      expect(doc.at('a')['href']).to eq('https://x.test/"><script>/a/b/issues/1')
    end

    it 'ignores a repository that is not owner/name' do
      bad = build_processor(described_class, 'repository' => '"><x>')
      expect(links('<p>#1 1a2b3c4</p>', using: bad)).to be_empty
    end
  end

  it 'uses a GitHub Enterprise base url' do
    ghe = build_processor(described_class, 'repository' => 'octo/repo',
                                           'base_url' => 'https://git.example.com/')
    expect(links('<p>#1 @me</p>', using: ghe).map { |l| l[1] })
      .to eq(['https://git.example.com/octo/repo/issues/1', 'https://git.example.com/me'])
  end

  describe '#html_may_apply?' do
    it 'is false for html without references' do
      expect(processor.html_may_apply?('<p>plain text</p>')).to be(false)
    end

    it 'is true for html with a candidate' do
      ['<p>#1</p>', '<p>@x</p>', '<p>1a2b3c4</p>'].each do |html|
        expect(processor.html_may_apply?(html)).to be(true)
      end
    end
  end

  it 'leaves the document unchanged without references' do
    html = html_page('<p>nothing</p>')
    expect(processor.on_handle_html(html)).to equal(html)
  end
end

RSpec.describe 'github references (github-processor)' do
  include SiteHelpers

  def build(config)
    build_site(
      {
        'index.md' => "---\nlayout: default\n---\nFixes #7 by @octocat in 1a2b3c4.\n",
        '_config.yml' => config
      }
    )
  end

  it 'reads the repository from the site config' do
    built = build(<<~YML)
      repository: octo/site
      jekyll-spaceship:
        processors:
          - github-processor
    YML
    hrefs = built.html('index.html').css('a').map { |a| a['href'] }
    expect(hrefs).to eq([
      'https://github.com/octo/site/issues/7',
      'https://github.com/octocat',
      'https://github.com/octo/site/commit/1a2b3c4'
    ])
  ensure
    built&.cleanup
  end

  it 'prefers the processor repository' do
    built = build(<<~YML)
      repository: octo/site
      jekyll-spaceship:
        processors:
          - github-processor
        github-processor:
          repository: other/repo
    YML
    expect(built.html('index.html').at('a')['href']).to eq('https://github.com/other/repo/issues/7')
  ensure
    built&.cleanup
  end

  it 'is off unless listed' do
    built = build("repository: octo/site\n")
    expect(built.html('index.html').css('a')).to be_empty
  ensure
    built&.cleanup
  end
end
