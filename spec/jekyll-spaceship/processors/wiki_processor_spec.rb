# frozen_string_literal: true

require 'jekyll-spaceship/processors/wiki-processor'

RSpec.describe Jekyll::Spaceship::WikiProcessor do
  include SiteHelpers

  # pages, a post, a collection document and static files to link to
  FILES = {
    'getting-started.md' => "---\ntitle: Getting Started\n---\nHi.\n",
    'docs/setup.md' => "---\ntitle: Setup Guide\n---\n## Install It\n",
    'docs/guide/index.md' => "---\n---\nGuide.\n",
    'other/setup.md' => "---\n---\nOther setup.\n",
    'about.html' => "---\ntitle: About Us\n---\nAbout.\n",
    'tips.md' => "---\ntitle: About\n---\nTips.\n",
    'feed.xml' => "---\n---\n<feed/>\n",
    '_posts/2024-01-02-hello-world.md' => "---\n---\nHello.\n",
    '_notes/deep/idea.md' => "---\ntitle: Big Idea\n---\nIdea.\n",
    'assets/diagram.png' => 'png',
    'assets/manual.pdf' => 'pdf',
    'index.md' => "---\n---\nHome.\n"
  }.freeze

  before(:all) do
    @built = build_site(FILES.merge('_config.yml' => "collections:\n  notes:\n    output: true\n"))
  end

  after(:all) do
    @built.cleanup
    Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, [])
  end

  let(:site) { @built.site }
  let(:page) { site.pages.find { |p| p.name == 'index.md' } }

  def wiki(config = {})
    processor = build_processor(described_class, config)
    processor.instance_variable_set(:@page, page)
    processor
  end

  # markdown stage, then kramdown
  def render(markdown, using: wiki)
    parse_html(html_page(markdown_to_html(process_markdown(using, markdown))))
  end

  def links(markdown, using: wiki)
    render(markdown, using: using).css('a').map { |a| [a['href'], a.text, a['class']] }
  end

  it 'is not enabled by default' do
    expect(Jekyll::Spaceship::Config::DEFAULT_CONFIG['processors']).not_to include('wiki-processor')
  end

  describe 'resolving' do
    it 'links a page by its title' do
      expect(links('See [[Getting Started]].')).to eq([['/getting-started.html', 'Getting Started', 'wiki-link']])
    end

    it 'links a page by its file name, ignoring case, dashes, underscores and spaces' do
      expect(links('[[getting_started]] [[GETTING-STARTED]] [[Getting  started]]').map(&:first))
        .to eq(['/getting-started.html'] * 3)
    end

    it 'links a page by a path or the end of one' do
      expect(links('[[docs/setup]] [[other/setup.md]] [[/docs/setup]]').map(&:first))
        .to eq(['/docs/setup.html', '/other/setup.html', '/docs/setup.html'])
    end

    it 'links an index page by its folder name' do
      expect(links('[[guide]]').map(&:first)).to eq(['/docs/guide/'])
    end

    it 'links posts by title and by slug' do
      expect(links('[[Hello World]] [[hello-world]]').map(&:first)).to eq(['/2024/01/02/hello-world.html'] * 2)
    end

    it 'links collection documents by title, name and path' do
      expect(links('[[Big Idea]] [[idea]] [[deep/idea]]').map(&:first)).to eq(['/notes/deep/idea.html'] * 3)
    end

    it 'links html pages and static files' do
      expect(links('[[About Us]] [[manual.pdf]]').map(&:first)).to eq(['/about.html', '/assets/manual.pdf'])
    end

    it 'does not link pages that are not html' do
      expect(render('[[feed]]').at('a')).to be_nil
    end

    it 'takes the first match of an ambiguous name, by path, and warns' do
      warnings = logged(:warn) { @links = links('[[setup]]') }
      expect(@links.map(&:first)).to eq(['/docs/setup.html'])
      expect(warnings).to include('[[setup]]').and include('/other/setup.html')
    end

    it 'prefers a title match over a file name match, without a warning' do
      warnings = logged(:warn) { @links = links('[[about]]') }
      expect(@links.map(&:first)).to eq(['/tips.html'])
      expect(warnings).not_to include('[[about]]')
    end
  end

  describe 'labels and headings' do
    it 'sets the text with a pipe' do
      expect(links('[[Getting Started|start here]]')).to eq([['/getting-started.html', 'start here', 'wiki-link']])
    end

    it 'links a heading of another page as Kramdown ids it' do
      heading = "It's -- “done” & _ok_!"
      id = markdown_to_html("## #{heading}")[/id="([^"]*)"/, 1]
      expect(links("[[Setup Guide#Install It]] [[docs/setup##{heading}|x]]").map(&:first))
        .to eq(['/docs/setup.html#install-it', "/docs/setup.html##{id}"])
    end

    it 'shows the page and heading when no label is given' do
      expect(links('[[Setup Guide#Install It]]').map { |l| l[1] }).to eq(['Setup Guide > Install It'])
    end

    it 'links a heading of the same page' do
      expect(links('[[#Install It]] [[#Install It|up]]')).to eq([
        ['#install-it', 'Install It', 'wiki-link'], ['#install-it', 'up', 'wiki-link']
      ])
    end

    it 'escapes the label and the target' do
      doc = render('[[Getting Started|<b>"x"</b> & y]]')
      expect(doc.at('b')).to be_nil
      expect(doc.at('a').text).to eq('<b>"x"</b> & y')
    end
  end

  describe 'missing targets' do
    it 'renders a span and warns with the page path' do
      warnings = logged(:warn) { @doc = render('[[Nowhere|gone]]') }
      expect(@doc.at('a')).to be_nil
      expect(@doc.at('span.wiki-link-missing').text).to eq('gone')
      expect(warnings).to include('index.md').and include('[[Nowhere|gone]]')
    end

    it 'can be quiet' do
      warnings = logged(:warn) { render('[[Nowhere]]', using: wiki('warn' => false)) }
      expect(warnings).not_to include('Nowhere')
    end

    it 'uses the configured classes' do
      doc = render('[[Getting Started]] [[Nowhere]]', using: wiki('class' => 'wl', 'missing_class' => 'gone'))
      expect(doc.at('a')['class']).to eq('wl')
      expect(doc.at('span')['class']).to eq('gone')
    end
  end

  describe 'embeds' do
    it 'embeds a static image' do
      img = render('![[diagram.png]]').at('img')
      expect([img['src'], img['alt']]).to eq(['/assets/diagram.png', 'diagram'])
    end

    it 'takes alt text or a size after the pipe' do
      doc = render("![[diagram.png|A chart]]\n\n![[assets/diagram.png|300]]\n\n![[diagram.png|30x20]]")
      expect(doc.css('img').map { |i| [i['alt'], i['width'], i['height']] })
        .to eq([['A chart', nil, nil], ['diagram', '300', nil], ['diagram', '30', '20']])
    end

    it 'links pages and other files instead of embedding them' do
      expect(links('![[Getting Started]] ![[manual.pdf]]').map(&:first))
        .to eq(['/getting-started.html', '/assets/manual.pdf'])
    end

    it 'marks a missing image as missing' do
      expect(render('![[nothing.png]]').at('span.wiki-link-missing').text).to eq('nothing.png')
    end
  end

  describe 'markdown' do
    it 'keeps a link with a label in a table cell' do
      doc = render("| a | b |\n|---|---|\n| [[Getting Started|start]] | [[about us\\|About]] |\n")
      expect(doc.css('td').map(&:text)).to eq(%w[start About])
      expect(doc.css('td a').size).to eq(2)
    end

    it 'keeps a labelled link at the start of a line or in a list' do
      doc = render("[[Getting Started|start]] here\n\n- [[About Us|about]] item\n")
      expect(doc.at('table')).to be_nil
      expect(doc.css('p a, li a').map(&:text)).to eq(%w[start about])
    end

    it 'leaves code alone' do
      markdown = <<~TEXT
        `[[ -f x ]]`

        ```sh
        [[ -f x || -d y ]]
        ```

        ~~~
        [[ -f x ]]
        ~~~

            [[ -f x ]]

        <pre>[[Getting Started]]</pre>

        <span title="[[Getting Started]]">t</span>

        <!-- [[Getting Started]] -->
      TEXT
      doc = render(markdown)
      expect(doc.css('a, span.wiki-link-missing')).to be_empty
      expect(doc.css('code').map(&:text)).to all(include('[[ -f x'))
      expect(doc.at('span[title]')['title']).to eq('[[Getting Started]]')
    end

    it 'links in list continuation paragraphs, which are not code' do
      doc = render("- item\n\n    more [[Getting Started]]\n")
      expect(doc.at('li a')['href']).to eq('/getting-started.html')
    end

    it 'leaves escaped links as text' do
      doc = render('\[[Getting Started]]')
      expect(doc.at('a')).to be_nil
      expect(doc.at('p').text).to eq('[[Getting Started]]')
    end

    it 'skips content without links' do
      expect(wiki.markdown_may_apply?('no links [here]')).to be(false)
    end
  end
end
