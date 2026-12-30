# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::AlertProcessor do
  subject(:processor) { configured({}) }

  # Start from the class defaults, as the media processor spec does.
  def configured(config)
    processor = described_class.new
    merged = Jekyll::Spaceship::Config.deep_merge(described_class.config, config)
    processor.instance_variable_set(:@config, merged)
    processor
  end

  # html stage only: alerts need no markdown stage
  def render(markdown, using: processor)
    process_html(using, markdown_to_html(markdown))
  end

  def alert(markdown, using: processor)
    render(markdown, using: using).at('.markdown-alert')
  end

  describe 'alert types' do
    {
      'NOTE' => ['Note', 'octicon-info'],
      'TIP' => ['Tip', 'octicon-light-bulb'],
      'IMPORTANT' => ['Important', 'octicon-report'],
      'WARNING' => ['Warning', 'octicon-alert'],
      'CAUTION' => ['Caution', 'octicon-stop']
    }.each do |type, (title, icon)|
      it "renders [!#{type}] as a #{type.downcase} alert" do
        node = alert("> [!#{type}]\n> Body text.\n")
        expect(node.name).to eq('div')
        expect(node['class']).to eq("markdown-alert markdown-alert-#{type.downcase}")
        expect(node.at('p.markdown-alert-title').text).to eq(title)
        expect(node.at("p.markdown-alert-title svg.octicon.#{icon}")['aria-hidden']).to eq('true')
        expect(node.css('> p').map(&:text)).to eq([title, 'Body text.'])
      end
    end

    it 'matches the type in any case' do
      expect(alert("> [!warning]\n> Careful.\n")['class']).to include('markdown-alert-warning')
    end

    it "renders GitHub's five types byte for byte as before" do
      expected = JSON.parse(File.read(File.expand_path('../../fixtures/expected/alerts.json', __dir__)))
      expected.each do |markdown, html|
        expect(render(markdown).at('body').inner_html).to eq(html)
      end
    end
  end

  describe 'callout types' do
    {
      'ABSTRACT' => ['abstract', 'Abstract', 'octicon-note'],
      'SUMMARY' => ['abstract', 'Abstract', 'octicon-note'],
      'TLDR' => ['abstract', 'Abstract', 'octicon-note'],
      'INFO' => ['info', 'Info', 'octicon-info'],
      'TODO' => ['todo', 'Todo', 'octicon-tasklist'],
      'HINT' => ['tip', 'Tip', 'octicon-light-bulb'],
      'SUCCESS' => ['success', 'Success', 'octicon-check-circle'],
      'CHECK' => ['success', 'Success', 'octicon-check-circle'],
      'DONE' => ['success', 'Success', 'octicon-check-circle'],
      'QUESTION' => ['question', 'Question', 'octicon-question'],
      'HELP' => ['question', 'Question', 'octicon-question'],
      'FAQ' => ['question', 'Question', 'octicon-question'],
      'ATTENTION' => ['warning', 'Warning', 'octicon-alert'],
      'FAILURE' => ['failure', 'Failure', 'octicon-x'],
      'FAIL' => ['failure', 'Failure', 'octicon-x'],
      'MISSING' => ['failure', 'Failure', 'octicon-x'],
      'DANGER' => ['danger', 'Danger', 'octicon-zap'],
      'ERROR' => ['danger', 'Danger', 'octicon-zap'],
      'BUG' => ['bug', 'Bug', 'octicon-bug'],
      'EXAMPLE' => ['example', 'Example', 'octicon-list-unordered'],
      'QUOTE' => ['quote', 'Quote', 'octicon-quote'],
      'CITE' => ['quote', 'Quote', 'octicon-quote']
    }.each do |marker, (type, title, icon)|
      it "renders [!#{marker}] as a #{type} alert" do
        node = alert("> [!#{marker}]\n> Body text.\n")
        expect(node['class']).to eq("markdown-alert markdown-alert-#{type}")
        expect(node.at("p.markdown-alert-title svg.octicon.#{icon}")).not_to be_nil
        expect(node.css('> p').map(&:text)).to eq([title, 'Body text.'])
      end
    end

    it 'matches aliases in any case' do
      expect(alert("> [!Faq]\n> Why?\n")['class']).to eq('markdown-alert markdown-alert-question')
    end

    it 'uses configured titles for the new types' do
      node = alert("> [!TLDR]\n> Short.\n", using: configured('titles' => { 'abstract' => 'Kurz' }))
      expect(node.at('.markdown-alert-title').text).to eq('Kurz')
    end
  end

  describe 'custom titles' do
    it 'uses the text after the marker as the title' do
      node = alert("> [!TIP] Use the cache\n> Builds are faster.\n")
      expect(node['class']).to eq('markdown-alert markdown-alert-tip')
      expect(node.at('p.markdown-alert-title svg.octicon-light-bulb')).not_to be_nil
      expect(node.css('> p').map(&:text)).to eq(['Use the cache', 'Builds are faster.'])
    end

    it 'renders inline Markdown in the title' do
      title = alert("> [!NOTE] A *fancy* `title`\n> Body.\n").at('.markdown-alert-title')
      expect([title.at('em').text, title.at('code').text, title.text]).to eq(['fancy', 'title', 'A fancy title'])
    end

    it 'keeps inline Markdown in the body after a title' do
      node = alert("> [!NOTE] Title\n> Body with **bold**.\n")
      expect(node.css('> p').last.inner_html).to eq('Body with <strong>bold</strong>.')
    end

    it 'renders a title-only alert' do
      node = alert("> [!TIP] Title-only callout\n")
      expect(node.css('> *').map(&:name)).to eq(['p'])
      expect(node.at('.markdown-alert-title').text).to eq('Title-only callout')
    end

    it 'keeps later paragraphs after a title' do
      node = alert("> [!INFO] Heads up\n>\n> First.\n>\n> Second.\n")
      expect(node.css('> p').map(&:text)).to eq(['Heads up', 'First.', 'Second.'])
    end

    it 'ends the title at a hard line break' do
      node = alert("> [!NOTE] Title  \n> Body.\n")
      expect(node.css('> p').map(&:text)).to eq(%w[Title Body.])
      expect(node.at('br')).to be_nil
    end
  end

  describe 'foldable alerts' do
    it 'renders [!TYPE]- as a folded details element' do
      node = alert("> [!FAQ]- Why is it folded?\n> Because of the minus.\n")
      expect(node.name).to eq('details')
      expect(node['class']).to eq('markdown-alert markdown-alert-question')
      expect(node['open']).to be_nil
      summary = node.element_children.first
      expect([summary.name, summary['class'], summary.text]).to eq(['summary', 'markdown-alert-title', 'Why is it folded?'])
      expect(summary.at('svg.octicon-question')).not_to be_nil
      expect(node.at('> p').text).to eq('Because of the minus.')
    end

    it 'renders [!TYPE]+ open' do
      node = alert("> [!NOTE]+ Open\n> Body.\n")
      expect([node.name, node['open']]).to eq(['details', ''])
    end

    it 'uses the default title without text after the marker' do
      node = alert("> [!WARNING]-\n> Body.\n")
      expect(node.at('summary').text).to eq('Warning')
      expect(node.at('> p').text).to eq('Body.')
    end

    it 'keeps an id and classes set on the blockquote' do
      node = alert("> [!TIP]- Title\n> Text.\n{: #t1 .wide}\n")
      expect([node.name, node['id'], node['class']]).to eq(['details', 't1', 'markdown-alert markdown-alert-tip wide'])
    end

    it 'keeps block content in the body' do
      node = alert("> [!EXAMPLE]+ Steps\n>\n> - one\n> - two\n")
      expect(node.css('li').map(&:text)).to eq(%w[one two])
    end
  end

  describe 'content' do
    it 'keeps paragraphs, lists and inline formatting' do
      node = alert("> [!TIP]\n>\n> Use **this**.\n>\n> - one\n> - two\n")
      expect(node.at('strong').text).to eq('this')
      expect(node.css('li').map(&:text)).to eq(%w[one two])
      expect(node.at('blockquote')).to be_nil
    end

    it 'replaces the blockquote' do
      doc = render("> [!NOTE]\n> Text.\n")
      expect(doc.at('blockquote')).to be_nil
    end

    it 'keeps an id and classes set on the blockquote' do
      node = alert("> [!NOTE]\n> Text.\n{: #n1 .wide}\n")
      expect(node['id']).to eq('n1')
      expect(node['class']).to eq('markdown-alert markdown-alert-note wide')
    end

    it 'renders alerts inside lists' do
      expect(alert("- item\n\n  > [!CAUTION]\n  > In a list.\n").at('p:last-child').text).to eq('In a list.')
    end
  end

  describe 'blockquotes that stay blockquotes' do
    it 'leaves a marker glued to the text after it' do
      doc = render("> [!NOTE]same line\n> Text.\n")
      expect([doc.at('blockquote p').text, doc.at('.markdown-alert')]).to eq(["[!NOTE]same line\nText.", nil])
    end

    it 'leaves unknown types' do
      expect(render("> [!UNKNOWN]\n> Text.\n").at('blockquote')).not_to be_nil
    end

    it 'leaves unknown types with a title or a fold marker' do
      expect(render("> [!UNKNOWN]- Title\n> Text.\n").at('blockquote')).not_to be_nil
    end

    it 'leaves a marker with nothing after it' do
      expect(render("> [!NOTE]\n").at('blockquote')).not_to be_nil
    end

    it 'leaves a marker that is not at the start of the quote' do
      expect(render("> Text first.\n>\n> [!NOTE]\n> More.\n").at('.markdown-alert')).to be_nil
    end

    it 'leaves code alone' do
      doc = render("```\n> [!NOTE]\n> Text.\n```\n")
      expect(doc.at('pre').text).to eq("> [!NOTE]\n> Text.\n")
    end

    it 'does not nest an alert in an alert' do
      node = alert("> [!NOTE]\n> Outer.\n>\n> > [!TIP]\n> > Inner.\n")
      expect(node.at('blockquote p').text).to eq("[!TIP]\nInner.")
    end
  end

  describe 'styles' do
    it 'adds the default css to the head once' do
      doc = render("> [!NOTE]\n> A.\n\n> [!TIP]\n> B.\n")
      styles = doc.css('head style').select { |s| s.text.include?('.markdown-alert') }
      expect(styles.size).to eq(1)
    end

    it 'puts the css before the site stylesheets, so they win' do
      page = html_page("<blockquote><p>[!NOTE]\nA.</p></blockquote>",
                       head: '<link rel="stylesheet" href="/site.css">')
      doc = parse_html(processor.on_handle_html(page))
      expect(doc.at('head').element_children.map(&:name)).to eq(%w[title style link])
    end

    it 'adds no css with css: false' do
      doc = render("> [!NOTE]\n> A.\n", using: configured('css' => false))
      expect(doc.at('.markdown-alert')).not_to be_nil
      expect(doc.at('head style')).to be_nil
    end

    it 'styles every type for light and dark mode' do
      css = render("> [!NOTE]\n> A.\n").at('head style').text
      %w[abstract info todo success question failure danger bug example quote].each do |type|
        expect(css.scan(".markdown-alert-#{type}{--markdown-alert-color:").size).to eq(2)
      end
    end

    it 'makes the summary of a foldable alert clickable' do
      css = render("> [!NOTE]-\n> A.\n").at('head style').text
      expect(css).to include('summary.markdown-alert-title{cursor:pointer')
    end

    it 'adds no css to pages without alerts' do
      expect(render("> Just a quote.\n").at('head style')).to be_nil
    end
  end

  describe 'options' do
    it 'uses configured titles' do
      node = alert("> [!WARNING]\n> Achtung.\n", using: configured('titles' => { 'warning' => 'Achtung' }))
      expect(node.at('.markdown-alert-title').text).to eq('Achtung')
    end

    it 'uses a configured class prefix' do
      node = render("> [!TIP]\n> Text.\n", using: configured('class' => 'callout')).at('.callout')
      expect(node['class']).to eq('callout callout-tip')
      expect(node.at('p.callout-title')).not_to be_nil
    end

    it 'escapes configured titles' do
      node = alert("> [!NOTE]\n> Text.\n", using: configured('titles' => { 'note' => '<b>x</b>' }))
      expect(node.at('.markdown-alert-title').text).to eq('<b>x</b>')
    end
  end

  describe 'skip check' do
    it 'needs a marker in the html' do
      expect(processor.html_may_apply?('<blockquote><p>Hi</p></blockquote>')).to be(false)
      expect(processor.html_may_apply?("<blockquote>\n<p>[!NOTE]\nHi</p></blockquote>")).to be(true)
    end

    it 'marks the page as handled only when an alert was rendered' do
      render("> Just a quote.\n")
      expect(processor.handled).to be(false)
      render("> [!NOTE]\n> Text.\n")
      expect(processor.handled).to be(true)
    end
  end
end
