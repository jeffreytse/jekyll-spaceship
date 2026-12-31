# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::EmojiProcessor do
  subject(:processor) { configured({}) }

  # Start from the class defaults rather than Processor#config: that hash
  # is shared through the global Config store and may hold another spec's
  # site config.
  def configured(config)
    build_processor(described_class, config)
  end

  let(:image) { configured('format' => 'image') }

  def render(body, with: processor)
    process_html(with, body).at('body')
  end

  # The characters of the emoji rendered as text (the default format)
  def emoji_chars(node)
    node.css('span.emoji').map(&:text)
  end

  # The shortcodes of the emoji rendered as images
  def emoji_titles(node)
    node.css('img.emoji').map { |img| img['title'] }
  end

  # A custom emoji: an image with no Unicode character (older gemoji
  # versions ship some, e.g. :octocat:)
  def stub_custom_emoji(name)
    custom = Emoji::Character.new(nil)
    custom.add_alias(name)
    allow(Emoji).to receive(:find_by_alias).and_call_original
    allow(Emoji).to receive(:find_by_alias).with(name).and_return(custom)
  end

  describe 'defaults' do
    it 'renders emoji as Unicode characters, skipping code, pre, kbd and samp' do
      expect(described_class.config).to include('format' => 'unicode', 'exclude' => [])
    end

    it 'runs after the media processor, and before the figure, image and anchor processors' do
      priority = processor.priority
      expect(priority).to be < build_processor(Jekyll::Spaceship::MediaProcessor).priority
      expect(priority).to be < build_processor(Jekyll::Spaceship::FigureProcessor).priority
      expect(priority).to be > build_processor(Jekyll::Spaceship::ImageProcessor).priority
      expect(priority).to be > build_processor(Jekyll::Spaceship::AnchorProcessor).priority
    end
  end

  describe 'the unicode format' do
    it 'renders the character in a labelled span' do
      span = render('<p>:smile:</p>').at('p > *')
      expect(span.to_html)
        .to eq('<span class="emoji" role="img" aria-label="grinning face with smiling eyes">😄</span>')
    end

    it 'uses the configured css class' do
      span = render('<p>:smile:</p>', with: configured('css' => { 'class' => 'my-emoji' })).at('span')
      expect(span['class']).to eq('my-emoji')
    end

    it 'labels an emoji with no description with its first alias, made readable' do
      custom = Emoji::Character.new(nil)
      custom.add_alias('happy_cat')
      custom.add_unicode_alias('😺')
      allow(Emoji).to receive(:find_by_alias).and_call_original
      allow(Emoji).to receive(:find_by_alias).with('happy_cat').and_return(custom)
      expect(render('<p>:happy_cat:</p>').at('span.emoji')['aria-label']).to eq('happy cat')
    end

    it 'loads no image' do
      expect(render('<p>:smile: :+1:</p>').css('img')).to be_empty
    end

    it 'falls back to an image for an emoji with no Unicode character' do
      stub_custom_emoji('octocat')
      img = render('<p>:octocat:</p>').at('img.emoji')
      expect([img['src'], img['alt'], img['title']])
        .to eq(['https://github.githubassets.com/images/icons/emoji/octocat.png', ':octocat:', ':octocat:'])
    end

    it 'leaves an emoji with no Unicode character as text without an image source' do
      stub_custom_emoji('octocat')
      body = render('<p>:octocat:</p>', with: configured('src' => ''))
      expect([body.at('img'), body.at('p').text]).to eq([nil, ':octocat:'])
    end
  end

  describe 'the image format' do
    it 'renders an image sized and aligned with the text, needing no script' do
      img = render('<p>:smile:</p>', with: image).at('img')
      expect(img.attributes.transform_values(&:value)).to eq(
        'class' => 'emoji',
        'src' => 'https://github.githubassets.com/images/icons/emoji/unicode/1f604.png',
        'alt' => '😄', 'title' => ':smile:', 'width' => '20', 'height' => '20',
        'loading' => 'lazy', 'decoding' => 'async',
        'style' => 'height: 1em; width: auto; vertical-align: -0.1em;'
      )
    end

    it 'uses a custom image source' do
      body = render('<p>:smile:</p>', with: configured('format' => 'image', 'src' => 'https://cdn.example/emoji/'))
      expect(body.at('img')['src']).to eq('https://cdn.example/emoji/unicode/1f604.png')
    end

    it 'uses a custom css class' do
      body = render('<p>:smile:</p>', with: configured('format' => 'image', 'css' => { 'class' => 'my-emoji' }))
      expect(body.at('img')['class']).to eq('my-emoji')
    end

    it 'renders a custom emoji with its image' do
      stub_custom_emoji('octocat')
      img = render('<p>:octocat:</p>', with: image).at('img')
      expect([img['src'], img['alt']]).to eq(['https://github.githubassets.com/images/icons/emoji/octocat.png', ':octocat:'])
    end
  end

  describe 'replacement' do
    # #91: the spaces around an emoji used to be dropped
    it 'keeps the spaces around an emoji' do
      body = render('<p>Hello world! :smile: This is a test.</p>')
      expect(body.at('p').text).to eq('Hello world! 😄 This is a test.')
    end

    it 'keeps the space between two emoji' do
      expect(render('<p>:smile: :tada:</p>').at('p').text).to eq('😄 🎉')
    end

    it 'supports aliases with + and -' do
      expect(emoji_chars(render('<p>:+1: :-1:</p>'))).to eq(%w[👍 👎])
    end

    it 'replaces adjacent emoji' do
      expect(emoji_chars(render('<p>:smile::tada: :+1::smile:</p>'))).to eq(%w[😄 🎉 👍 😄])
    end

    it 'replaces emoji at the start and end of text' do
      expect(emoji_chars(render('<p>:tada: middle :smile:</p>'))).to eq(%w[🎉 😄])
    end

    it 'replaces emoji after punctuation and before letters' do
      body = render("<p>(:smile:) \":tada:\" it's raining :cat:s, :dog:s!</p>")
      expect(emoji_chars(body)).to eq(%w[😄 🎉 🐱 🐶])
    end

    it 'replaces emoji between CJK characters' do
      expect(render('<p>中文:smile:中文</p>').at('p').text).to eq('中文😄中文')
    end

    it 'leaves unknown aliases as text' do
      body = render('<p>:not_an_emoji:</p>')
      expect([body.at('span'), body.at('p').text]).to eq([nil, ':not_an_emoji:'])
    end

    it 'finds emoji right after an unknown alias' do
      expect(render('<p>:nope:smile:</p>').at('p').text).to eq(':nope😄')
    end

    it 'does not replace markup inside words, numbers and paths' do
      text = 'key:x:y a:b:c 12:100:00 std::one::two Hello:smile:world key:nope:smile:'
      body = render("<p>#{text}</p>")
      expect([body.at('.emoji'), body.at('p').text]).to eq([nil, text])
    end

    it 'does not replace escaped markup' do
      expect(render('<p>\:smile:</p>').at('.emoji')).to be_nil
    end

    it 'escapes the text around replaced emoji' do
      p = render('<p>&lt;b&gt; :smile:</p>').at('p')
      expect([p.at('b'), p.text]).to eq([nil, '<b> 😄'])
    end

    it 'works on fragments of pages without layout' do
      html = processor.on_handle_html('<p>frag :tada:</p>')
      expect(emoji_chars(parse_html(html))).to eq(%w[🎉])
    end

    it 'does not wrap fragments into a document' do
      expect(processor.on_handle_html('<p>:tada:</p>')).not_to include('<body')
    end
  end

  describe 'escaped markup in markdown' do
    def convert(markdown, with: processor)
      process_html(with, markdown_to_html(process_markdown(with, markdown))).at('body')
    end

    it 'renders \:smile: as the literal :smile:' do
      body = convert("Type \\:smile: to get :smile:\n")
      expect([body.at('p').text, emoji_chars(body)]).to eq(['Type :smile: to get 😄', %w[😄]])
    end

    it 'renders the literal in the image format too' do
      body = convert("\\:smile: and \\:+1:\n", with: image)
      expect([body.at('p').text, body.at('img')]).to eq([':smile: and :+1:', nil])
    end

    it 'leaves the backslash in code' do
      expect(convert("`\\:smile:`\n").at('code').text).to eq('\:smile:')
    end

    it 'leaves the backslash in indented code blocks' do
      expect(convert("    \\:smile:\n").at('pre').text).to eq("\\:smile:\n")
    end

    it 'leaves escaped unknown names alone' do
      expect(convert("\\:nope:\n").at('p').text).to eq(':nope:')
    end

    it 'keeps no marker in attributes' do
      body = convert("[a](/x \"see \\:smile:\")\n")
      expect(body.at('a')['title']).to eq('see :smile:')
    end
  end

  describe 'skipped content' do
    it 'does not touch attribute values' do
      p = render('<p title="see :smile: here">attr</p>').at('p')
      expect([p['title'], p.at('.emoji')]).to eq(['see :smile: here', nil])
    end

    it 'skips code, pre, kbd and samp' do
      body = render('<code>:smile:</code><pre>:smile:</pre><kbd>:smile:</kbd><samp>:smile:</samp>' \
                    '<pre><code>:tada:</code></pre>')
      expect(body.css('.emoji')).to be_empty
    end

    it 'skips scripts, styles, textareas and math scripts' do
      body = render('<script>":smile:"</script><style>/*:smile:*/</style><textarea>:smile:</textarea>' \
                    '<script type="math/tex; mode=display">f:x:y :smile:</script>')
      expect(body.css('.emoji')).to be_empty
    end

    it 'skips svg and MathML' do
      body = render('<svg><text>:smile:</text></svg><math><mi>:smile:</mi></math>')
      expect(body.css('.emoji')).to be_empty
    end

    it 'adds a configured exclude selector to the defaults' do
      body = render('<div class="raw">:smile:</div><code>:smile:</code><p>:tada:</p>',
                    with: configured('exclude' => '.raw'))
      expect(emoji_chars(body)).to eq(%w[🎉])
    end

    it 'accepts a list of exclude selectors' do
      body = render('<div class="a">:smile:</div><div class="b">:smile:</div><p>:tada:</p>',
                    with: configured('exclude' => ['.a', '.b']))
      expect(emoji_chars(body)).to eq(%w[🎉])
    end

    it 'skips code block titles, and keeps emoji in other figure captions' do
      body = render('<figure class="code-block"><figcaption class="code-title">:smile:</figcaption></figure>' \
                    '<figure><figcaption>:tada:</figcaption></figure>', with: configured('exclude' => ''))
      expect(emoji_chars(body)).to eq(%w[🎉])
    end

    it 'still skips code when exclude is empty' do
      body = render('<code>:smile:</code>', with: configured('exclude' => ''))
      expect(body.css('.emoji')).to be_empty
    end
  end

  describe 'math' do
    it 'leaves inline and display math alone' do
      text = '$f:x:y$ and $1:100:2$ and $$a :smile: b$$ and \(:smile:\) and \[:tada:\]'
      body = render("<p>#{text}</p>")
      expect([body.at('.emoji'), body.at('p').text]).to eq([nil, text])
    end

    it 'replaces emoji outside math' do
      expect(emoji_chars(render('<p>:smile: $x:y:z$ :tada:</p>'))).to eq(%w[😄 🎉])
    end

    it 'does not take an escaped dollar for math' do
      expect(emoji_chars(render('<p>\$5 :smile: \$6</p>'))).to eq(%w[😄])
    end

    it 'replaces emoji after a lone dollar' do
      expect(emoji_chars(render('<p>costs $5 :smile:</p>'))).to eq(%w[😄])
    end

    # what counts as math is what mathjax-processor takes for math
    it 'replaces emoji between prices, which are no math' do
      expect(emoji_chars(render('<p>costs $5 :smile: and $10</p>'))).to eq(%w[😄])
    end

    it 'replaces emoji in $ ... $ with whitespace just inside, unless mathjax allows it' do
      expect(emoji_chars(render('<p>a $ :smile: $ b</p>'))).to eq(%w[😄])
      Jekyll::Spaceship::Config.class_variable_get(:@@store)['mathjax-processor'] =
        { 'dollars' => { 'allow_space' => true } }
      expect(emoji_chars(render('<p>a $ :smile: $ b</p>'))).to eq([])
    end
  end

  describe 'feeds' do
    it 'turns emoji images into their character, which readers show without loading anything' do
      stub_custom_emoji('octocat')
      body = render('<p>:smile: :octocat:</p>', with: image)
      image.on_handle_feed(body, 'https://example.com/post/')
      expect([body.at('img'), body.at('p').text]).to eq([nil, '😄 :octocat:'])
    end

    it 'leaves other images alone' do
      body = render('<p><img src="/a.png" alt="a"> :smile:</p>', with: image)
      image.on_handle_feed(body, 'https://example.com/post/')
      expect(body.css('img').map { |img| img['src'] }).to eq(['/a.png'])
    end
  end

  describe 'handled flag' do
    it 'is set when an emoji was replaced' do
      render('<p>:smile:</p>')
      expect(processor.handled).to be true
    end

    it 'is not set when nothing was replaced' do
      render('<p>plain: text</p>')
      expect(processor.handled).to be false
    end

    it 'returns the content unchanged when nothing was replaced' do
      html = html_page('<p>plain: text</p>')
      expect(processor.on_handle_html(html)).to equal(html)
    end
  end

  describe 'skip check' do
    it 'needs emoji markup, or an entity that could hide it, in html' do
      expect(['<p>:smile:</p>', '<p>&#58;smile&#58;</p>', '<p>a: b</p>'].map { |h| processor.html_may_apply?(h) })
        .to eq([true, true, false])
    end

    it 'needs an escaped colon in markdown' do
      expect(['\:smile:', ':smile:'].map { |m| processor.markdown_may_apply?(m) }).to eq([true, false])
    end
  end
end
