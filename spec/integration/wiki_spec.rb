# frozen_string_literal: true

# #184: wiki links in a real site build
RSpec.describe 'wiki links (wiki-processor)' do
  include SiteHelpers

  def config(cache: false)
    {
      'baseurl' => '/blog',
      'collections' => { 'notes' => { 'output' => true } },
      'jekyll-spaceship' => {
        'cache' => cache,
        'processors' => %w[table-processor wiki-processor]
      }
    }
  end

  def files
    {
      'docs/setup.md' => "---\nlayout: default\ntitle: Setup\n---\n## Install It\n\nBack to [[index|home]].\n",
      'index.md' => <<~TEXT,
        ---
        layout: default
        title: Home
        ---
        See [[Setup]], the [[setup#Install It|install steps]], [[Hello World]]
        and [[Big Idea]]. ![[diagram.png|Diagram]] [[Nowhere]]

        | Page | Note |
        |------|------|
        | [[Setup|setup page]] | [[Big Idea\\|idea]] |

        ```sh
        [[ -f x ]] && echo [[Setup]]
        ```
      TEXT
      '_posts/2024-01-02-hello-world.md' => "---\nlayout: default\n---\nSee [[Setup]].\n",
      '_notes/idea.md' => "---\nlayout: default\ntitle: Big Idea\n---\nIdea.\n",
      'assets/diagram.png' => 'png'
    }
  end

  before do
    allow(Jekyll::Cache).to receive(:clear_if_config_changed) if defined?(Jekyll::Cache)
  end

  after { @built&.cleanup }
  after(:all) { Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, []) }

  def hrefs(path)
    @built.html(path).css('body a').map { |a| [a.text, a['href']] }
  end

  it 'links pages, posts and documents under the baseurl' do
    warnings = logged(:warn) { @built = build_site(files, config: config) }

    expect(hrefs('index.html')).to eq([
      ['Setup', '/blog/docs/setup.html'],
      ['install steps', '/blog/docs/setup.html#install-it'],
      ['Hello World', '/blog/2024/01/02/hello-world.html'],
      ['Big Idea', '/blog/notes/idea.html'],
      ['setup page', '/blog/docs/setup.html'],
      ['idea', '/blog/notes/idea.html']
    ])
    expect(hrefs('2024/01/02/hello-world.html')).to eq([['Setup', '/blog/docs/setup.html']])
    expect(hrefs('docs/setup.html')).to eq([['home', '/blog/']])
    expect(warnings).to include('index.md').and include('[[Nowhere]]')
  end

  it 'embeds images, marks missing pages and leaves code alone' do
    @built = build_site(files, config: config)
    doc = @built.html('index.html')

    expect(doc.at('img').to_h.values_at('src', 'alt')).to eq(['/blog/assets/diagram.png', 'Diagram'])
    expect(doc.at('span.wiki-link-missing').text).to eq('Nowhere')
    expect(doc.css('td').size).to eq(2)
    expect(doc.at('pre code').text).to eq("[[ -f x ]] && echo [[Setup]]\n")
  end

  it 'updates cached pages when a linked page changes' do
    @built = build_site(files, config: config(cache: true))
    expect(hrefs('index.html').first).to eq(['Setup', '/blog/docs/setup.html'])

    File.write(File.join(@built.dir, 'docs/setup.md'), "---\nlayout: default\ntitle: Install\n---\nMoved.\n")
    File.write(File.join(@built.dir, 'install.md'), "---\nlayout: default\ntitle: Setup\n---\nNew.\n")
    @built.site.process

    expect(hrefs('index.html').first).to eq(['Setup', '/blog/install.html'])
  end
end
