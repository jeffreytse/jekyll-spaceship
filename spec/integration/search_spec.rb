# frozen_string_literal: true

require 'json'

RSpec.describe 'search index (search-processor)' do
  include SiteHelpers

  posts = {
    '_posts/2024-01-01-hello.md' => <<~MD,
      ---
      title: Hello
      tags: [intro, news]
      secret: do not publish
      ---
      Hello **world**, see [the docs](https://example.com).
    MD
    '_posts/2024-01-02-hidden.md' => <<~MD,
      ---
      title: Hidden
      search: false
      ---
      Not in the index.
    MD
    '_posts/2024-01-03-code.md' => <<~MD,
      ---
      title: Code
      ---
      Styled <style>.x { color: red; }</style><script>var t = 1;</script>
      <noscript>No JS</noscript><template><b>tpl</b></template>text.

      ```js
      call();
      ```
    MD
    'about.md' => "---\ntitle: About\n---\nAbout this site.\n",
    '_docs/guide.md' => "---\ntitle: Guide\n---\nHow to use it.\n"
  }

  def index(built, filename = 'elastic-search.json')
    JSON.parse(built.output(filename))
  end

  context 'when enabled' do
    before(:all) do
      @built = build_site(
        posts.merge('_config.yml' => <<~YML)
          baseurl: /blog
          collections:
            docs:
              output: true
          jekyll-spaceship:
            processors:
              - search-processor
        YML
      )
    end

    after(:all) { @built.cleanup }

    let(:entries) { index(@built) }
    let(:hello) { entries.find { |e| e['title'] == 'Hello' } }

    it 'writes one entry per searchable post' do
      expect(entries.map { |e| e['title'] }).to eq(%w[Hello Code])
    end

    it 'leaves pages and other collections out by default' do
      expect(entries.map { |e| e['title'] }).not_to include('About', 'Guide')
    end

    it 'leaves the text of scripts, styles and templates out' do
      code = entries.find { |e| e['title'] == 'Code' }
      expect(code['content']).to eq('Styled text. call();')
    end

    it 'skips posts with search: false' do
      expect(entries.map { |e| e['title'] }).not_to include('Hidden')
    end

    it 'includes the url with the baseurl' do
      expect(hello['url']).to eq('/blog/2024/01/01/hello.html')
    end

    it 'includes the rendered content as plain text' do
      expect(hello['content']).to eq('Hello world, see the docs.')
    end

    it 'includes only the default front matter fields' do
      expect(hello.keys).to contain_exactly('url', 'content', 'title', 'date', 'categories', 'tags')
      expect(hello['tags']).to eq(%w[intro news])
    end

    it 'does not publish other front matter' do
      expect(hello).not_to have_key('secret')
    end

    it 'writes dates as ISO 8601' do
      expect(hello['date']).to start_with('2024-01-01T00:00:00')
    end
  end

  context 'with markup that belongs in the head or ends the document' do
    before(:all) do
      @built = build_site({
        '_posts/2024-01-01-markup.md' => <<~MD,
          ---
          title: Markup
          ---
          Before <title>Inline title</title><meta name="x" content="y"> middle

          </body></html>

          After the end.
        MD
        '_config.yml' => "jekyll-spaceship:\n  processors:\n    - search-processor\n"
      })
    end

    after(:all) { @built.cleanup }

    it 'keeps all the text, in order' do
      # Kramdown escapes the stray end tags, so they are text
      expect(index(@built).first['content'])
        .to eq('Before Inline title middle </body></html> After the end.')
    end
  end

  context 'with custom options' do
    before(:all) do
      @built = build_site(
        posts.merge('_config.yml' => <<~YML)
          jekyll-spaceship:
            processors:
              - search-processor
            search-processor:
              filename: search.json
              fields: [title, secret]
        YML
      )
    end

    after(:all) { @built.cleanup }

    it 'writes the configured file with the configured fields' do
      hello = index(@built, 'search.json').find { |e| e['title'] == 'Hello' }
      expect(hello.keys).to contain_exactly('url', 'content', 'title', 'secret')
    end
  end

  context 'with collections and pages' do
    before(:all) do
      @built = build_site(
        posts.merge(
          'secret.md' => "---\ntitle: Secret\nsearch: false\n---\nHidden page.\n",
          'assets/site.scss' => "---\n---\nbody { color: red; }\n",
          '_notes/note.md' => "---\ntitle: Note\n---\nNot written out.\n",
          '_config.yml' => <<~YML
            collections:
              docs:
                output: true
              notes:
                output: false
            jekyll-spaceship:
              processors:
                - search-processor
              search-processor:
                collections: [docs, notes, posts]
                pages: true
          YML
        )
      )
    end

    after(:all) { @built.cleanup }

    let(:entries) { index(@built) }

    it 'indexes the listed collections in order, then the pages' do
      expect(entries.map { |e| e['title'] }).to eq(%w[Guide Hello Code About])
    end

    it 'gives pages and documents their url and content' do
      about = entries.find { |e| e['title'] == 'About' }
      guide = entries.find { |e| e['title'] == 'Guide' }
      expect([about['url'], about['content']]).to eq(['/about.html', 'About this site.'])
      expect([guide['url'], guide['content']]).to eq(['/docs/guide.html', 'How to use it.'])
    end

    it 'leaves out pages with search: false, pages that are not html and unwritten collections' do
      expect(entries.map { |e| e['url'] }).not_to include('/secret.html', '/assets/site.css')
      expect(entries.map { |e| e['title'] }).not_to include('Note')
    end
  end

  context 'with a content limit' do
    long_posts = (1..40).to_h do |i|
      date = format('2024-%<month>02d-%<day>02d', month: (i / 28) + 1, day: (i % 28) + 1)
      ["_posts/#{date}-long-#{i}.md",
       "---\ntitle: Long #{i}\n---\n#{(['lorem ipsum dolor'] * 400).join(' ')}\n"]
    end

    before(:all) do
      @built = build_site(
        posts.merge(long_posts).merge('_config.yml' => <<~YML)
          jekyll-spaceship:
            processors:
              - search-processor
            search-processor:
              content_limit: 100
        YML
      )
    end

    after(:all) { @built.cleanup }

    let(:entries) { index(@built) }

    it 'keeps each entry within the limit' do
      expect(entries.map { |e| e['content'].length }.max).to be <= 100
    end

    it 'cuts at a word boundary' do
      long = entries.find { |e| e['title'] == 'Long 1' }
      expect(long['content']).to match(/\A(?:(?:lorem|ipsum|dolor) )*(?:lorem|ipsum|dolor)\z/)
    end

    it 'leaves shorter content whole' do
      hello = entries.find { |e| e['title'] == 'Hello' }
      expect(hello['content']).to eq('Hello world, see the docs.')
    end

    it 'keeps the index within a size budget' do
      bytes = File.size(File.join(@built.dir, '_site', 'elastic-search.json'))
      # 41 entries of at most 100 characters of content plus url, title,
      # date and tags; without the limit this index is over 200 KB
      expect(bytes).to be < 16 * 1024
    end
  end

  context 'with a content limit of zero' do
    before(:all) do
      @built = build_site(
        posts.merge('_config.yml' => <<~YML)
          jekyll-spaceship:
            processors:
              - search-processor
            search-processor:
              content_limit: 0
        YML
      )
    end

    after(:all) { @built.cleanup }

    it 'indexes the whole content' do
      hello = index(@built).find { |e| e['title'] == 'Hello' }
      expect(hello['content']).to eq('Hello world, see the docs.')
    end
  end

  context 'when drafts are shown' do
    before(:all) do
      @built = build_site(
        posts.merge(
          '_drafts/wip.md' => "---\ntitle: WIP\n---\nDraft.\n",
          '_config.yml' => <<~YML
            show_drafts: true
            jekyll-spaceship:
              processors:
                - search-processor
          YML
        )
      )
    end

    after(:all) { @built.cleanup }

    it 'leaves drafts out of the index' do
      expect(@built.site.posts.docs.map { |p| p.data['title'] }).to include('WIP')
      expect(index(@built).map { |e| e['title'] }).not_to include('WIP')
    end
  end

  context 'when not enabled' do
    before(:all) { @built = build_site(posts) }
    after(:all) { @built.cleanup }

    it 'writes no index' do
      expect(File).not_to exist(File.join(@built.dir, '_site', 'elastic-search.json'))
    end
  end
end
