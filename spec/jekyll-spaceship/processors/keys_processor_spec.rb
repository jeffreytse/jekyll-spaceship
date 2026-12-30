# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::KeysProcessor do
  subject(:processor) { build_processor(described_class) }

  # markdown stage, kramdown, then the html stage
  def render(markdown, using: processor)
    render_markdown(using, markdown)
  end

  def body(markdown, using: processor)
    render(markdown, using: using).at('body')
  end

  # [[class, text], ...] of each .keys span's kbd elements
  def keys(markdown, using: processor)
    body(markdown, using: using).css('span.keys').map do |span|
      span.css('kbd').map { |kbd| [kbd['class'], kbd.text] }
    end
  end

  it 'is not enabled by default' do
    expect(Jekyll::Spaceship::Config::DEFAULT_CONFIG['processors']).not_to include('keys-processor')
  end

  describe 'markup' do
    it 'renders a combination as pymdownx.keys does' do
      span = body('Press ++ctrl+alt+del++ now.').at('span.keys')
      expect(span.to_html).to eq(
        '<span class="keys"><kbd class="key-control">Ctrl</kbd><span>+</span>' \
        '<kbd class="key-alt">Alt</kbd><span>+</span><kbd class="key-delete">Del</kbd></span>'
      )
    end

    it 'keeps the text around the keys' do
      expect(body('Press ++ctrl+alt+del++ now.').at('p').text).to eq('Press Ctrl+Alt+Del now.')
    end

    it 'renders keys at the start of a line' do
      doc = body("++ctrl+c++ copies.\n")
      expect(doc.at('ul')).to be_nil
      expect(keys("++ctrl+c++ copies.\n")).to eq([[%w[key-control Ctrl], %w[key-c C]]])
    end

    it 'renders a single key' do
      expect(keys('Hit ++enter++.')).to eq([[%w[key-enter Enter]]])
    end

    it 'renders several combinations on a line' do
      expect(keys('Use ++ctrl+c++ and ++cmd+v++ then ++esc++.')).to eq([
        [%w[key-control Ctrl], %w[key-c C]],
        [%w[key-command Cmd], %w[key-v V]],
        [%w[key-escape Esc]]
      ])
    end

    it 'renders keys in headings, lists, tables and links' do
      md = "## Save ++ctrl+s++\n\n- ++tab++\n\n| a |\n|---|\n| ++f5++ |\n\n[go ++up++](/x)\n"
      doc = body(md)
      expect(doc.at('h2 span.keys kbd.key-s')).not_to be_nil
      expect(doc.at('li span.keys kbd.key-tab')).not_to be_nil
      expect(doc.at('td span.keys kbd.key-f5')).not_to be_nil
      expect(doc.at('a span.keys kbd.key-arrow-up')).not_to be_nil
    end
  end

  describe 'key names' do
    {
      'ctrl' => %w[key-control Ctrl],
      'control' => %w[key-control Ctrl],
      'cmd' => %w[key-command Cmd],
      'option' => %w[key-option Option],
      'opt' => %w[key-option Option],
      'shift' => %w[key-shift Shift],
      'win' => %w[key-windows Win],
      'return' => %w[key-enter Enter],
      'esc' => %w[key-escape Esc],
      'space' => %w[key-space Space],
      'backspace' => %w[key-backspace Backspace],
      'del' => %w[key-delete Del],
      'arrow-left' => %w[key-arrow-left Left],
      'up' => %w[key-arrow-up Up],
      'page-down' => ['key-page-down', 'Page Down'],
      'pg-up' => ['key-page-up', 'Page Up'],
      'home' => %w[key-home Home],
      'f1' => %w[key-f1 F1],
      'f24' => %w[key-f24 F24],
      'a' => %w[key-a A],
      '7' => %w[key-7 7],
      'minus' => %w[key-minus -]
    }.each do |name, expected|
      it "renders ++#{name}++ as #{expected.last}" do
        expect(keys("x ++#{name}++ y")).to eq([[expected]])
      end
    end

    it 'matches names in any case' do
      expect(keys('x ++Ctrl+Shift+P++ y')).to eq([[%w[key-control Ctrl], %w[key-shift Shift], %w[key-p P]]])
    end

    it 'shows unknown names as written, capitalised, without a class' do
      expect(keys('x ++ctrl+hyper-key++ y')).to eq([[%w[key-control Ctrl], [nil, 'Hyper-key']]])
    end
  end

  describe 'quoted keys' do
    it 'renders a double quoted key as written' do
      expect(keys('Press ++"Custom"++ now.')).to eq([[[nil, 'Custom']]])
    end

    it 'mixes quoted and named keys' do
      expect(keys('Press ++ctrl+"My Key"++ now.')).to eq([[%w[key-control Ctrl], [nil, 'My Key']]])
    end

    it 'renders a single quoted key' do
      expect(keys("Press ++'Fn Lock'++ now.")).to eq([[[nil, 'Fn Lock']]])
    end

    it 'keeps a + inside quotes' do
      expect(keys('Press ++ctrl+"a+b"++ now.')).to eq([[%w[key-control Ctrl], [nil, 'a+b']]])
    end

    it 'keeps markdown characters inside quotes as text' do
      expect(keys('Press ++"*a* _b_ --"++ now.')).to eq([[[nil, '*a* _b_ --']]])
    end

    it 'unescapes a backslash-escaped quote' do
      expect(keys('Press ++"say \"hi\""++ now.')).to eq([[[nil, 'say "hi"']]])
    end

    it 'escapes html in quoted keys' do
      doc = body('Press ++"<b>x</b>"++ and ++"&amp;"++.')
      expect(doc.at('b')).to be_nil
      expect(keys('Press ++"<b>x</b>"++ and ++"&amp;"++.')).to eq([[[nil, '<b>x</b>']], [[nil, '&amp;']]])
    end
  end

  describe 'text that stays text' do
    [
      'I write C++ every day.',
      'Then a++ b and c++;',
      'Compute x ++ y here.',
      'Loop i++ + ++j now.',
      'An open ++ctrl only.',
      'No ++ctrl alt++ spaces.',
      'Glued a++b++c here.'
    ].each do |text|
      it "leaves #{text.inspect}" do
        doc = body(text)
        expect(doc.at('span.keys')).to be_nil
        expect(doc.at('p').text).to eq(text)
      end
    end

    it 'leaves inline code' do
      doc = body('Type `++ctrl++` here.')
      expect(doc.at('code').text).to eq('++ctrl++')
      expect(doc.at('span.keys')).to be_nil
    end

    it 'leaves fenced code' do
      doc = body("```\n++ctrl+\"x\"++\n```\n")
      expect(doc.at('pre').text).to eq("++ctrl+\"x\"++\n")
      expect(doc.at('span.keys')).to be_nil
    end

    it 'leaves kbd, script and textarea' do
      html = '<p><kbd>++ctrl++</kbd></p><textarea>++ctrl++</textarea><script>a="++x++"</script>'
      doc = process_html(processor, html)
      expect(doc.at('span.keys')).to be_nil
    end

    it 'does not leave the page handled without keys' do
      render('Just C++.')
      expect(processor.handled).to be(false)
    end
  end

  describe 'escape' do
    it 'keeps \\++ literal' do
      doc = body('Write \++ctrl++ literally.')
      expect(doc.at('span.keys')).to be_nil
      expect(doc.at('p').text).to eq('Write ++ctrl++ literally.')
    end

    it 'keeps \\++ with quotes literal' do
      doc = body('Write \++"x"++ literally.')
      expect(doc.at('span.keys')).to be_nil
      expect(doc.at('p').text).to include('++')
    end

    it 'renders other keys on the same line' do
      expect(keys('Write \++ctrl++ for ++ctrl++.')).to eq([[%w[key-control Ctrl]]])
    end

    it 'leaves an escape in code alone' do
      expect(body('Type `\++ctrl++`.').at('code').text).to eq('\++ctrl++')
    end
  end

  describe 'options' do
    it 'uses a configured class' do
      doc = body('x ++ctrl++ y', using: build_processor(described_class, 'class' => 'shortcut'))
      expect(doc.at('span.shortcut kbd.key-control')).not_to be_nil
    end

    it 'uses a configured separator, escaped' do
      span = body('x ++ctrl+c++ y', using: build_processor(described_class, 'separator' => '<>')).at('span.keys')
      expect(span.css('> span').map(&:text)).to eq(['<>'])
    end

    it 'adds no separator when it is empty' do
      span = body('x ++ctrl+c++ y', using: build_processor(described_class, 'separator' => '')).at('span.keys')
      expect(span.css('> span')).to be_empty
      expect(span.css('kbd').size).to eq(2)
    end
  end

  describe 'styles' do
    it 'adds the default css to the head once' do
      doc = render('++ctrl++ and ++alt++')
      styles = doc.css("head style[data-spaceship='keys']")
      expect(styles.size).to eq(1)
      expect(styles.first.text).to include('.keys kbd')
    end

    it 'shows symbols the way MkDocs Material does' do
      css = render('++cmd++').at("head style[data-spaceship='keys']").text
      expect(css).to include('.keys .key-command::before{content:"\\2318')
      expect(css).to include('.keys .key-enter::after{content:"\\23CE')
    end

    it 'has dark colours' do
      expect(render('++cmd++').at('head style').text).to include('prefers-color-scheme:dark')
    end

    it 'puts the css before the site stylesheets, so they win' do
      page = html_page('<p>x ++ctrl++ y</p>', head: '<link rel="stylesheet" href="/site.css">')
      doc = parse_html(processor.on_handle_html(page))
      expect(doc.at('head').element_children.map(&:name)).to eq(%w[title style link])
    end

    it 'adds no css with css: false' do
      doc = render('++ctrl++', using: build_processor(described_class, 'css' => false))
      expect(doc.at('span.keys')).not_to be_nil
      expect(doc.at('head style')).to be_nil
    end

    it 'adds no css to pages without keys' do
      expect(render('C++ only').at('head style')).to be_nil
    end

    it 'uses the configured class in the css' do
      css = render('++cmd++', using: build_processor(described_class, 'class' => 'shortcut')).at('head style').text
      expect(css).to include('.shortcut kbd')
      expect(css).not_to include('.keys')
    end
  end

  describe 'skip checks' do
    it 'needs ++ in the markdown' do
      expect(processor.markdown_may_apply?('C+ only')).to be(false)
      expect(processor.markdown_may_apply?('\++x++')).to be(true)
    end

    it 'needs ++ in the html' do
      expect(processor.html_may_apply?('<p>C+</p>')).to be(false)
      expect(processor.html_may_apply?('<p>++ctrl++</p>')).to be(true)
    end
  end
end

RSpec.describe 'keyboard keys (keys-processor)' do
  include SiteHelpers

  def build(config)
    build_site(
      {
        'index.md' => "---\nlayout: default\n---\n++ctrl+alt+del++ restarts, ++ctrl+\"My Key\"++ too.\n\n" \
                      "Not \\++ctrl++ nor `++ctrl++` nor C++.\n",
        '_config.yml' => config
      }
    )
  end

  it 'renders keys and styles on a built site' do
    built = build(<<~YML)
      jekyll-spaceship:
        processors:
          - keys-processor
    YML
    doc = built.html('index.html')
    spans = doc.css('span.keys').map { |span| span.css('kbd').map(&:text) }
    expect(spans).to eq([%w[Ctrl Alt Del], ['Ctrl', 'My Key']])
    expect(doc.css('p').last.text).to eq('Not ++ctrl++ nor ++ctrl++ nor C++.')
    expect(doc.css("head style[data-spaceship='keys']").size).to eq(1)
  ensure
    built&.cleanup
  end

  it 'is off unless listed' do
    built = build("title: t\n")
    expect(built.html('index.html').at('span.keys')).to be_nil
  ensure
    built&.cleanup
  end
end
