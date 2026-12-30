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
    it 'leaves a marker followed by text on the same line' do
      doc = render("> [!NOTE] same line\n")
      expect([doc.at('blockquote p').text, doc.at('.markdown-alert')]).to eq(['[!NOTE] same line', nil])
    end

    it 'leaves unknown types' do
      expect(render("> [!DANGER]\n> Text.\n").at('blockquote')).not_to be_nil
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
