# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::EmojiProcessor do
  subject(:processor) { configured({}) }

  # Start from the class defaults rather than Processor#config: that hash
  # is shared through the global Config store and may hold another spec's
  # site config. Assign a new hash instead of mutating it.
  def configured(config)
    processor = described_class.new
    merged = Jekyll::Spaceship::Config.deep_merge(described_class.config, config)
    processor.instance_variable_set(:@config, merged)
    processor
  end

  def render(body, with: processor)
    process_html(with, body).at('body')
  end

  def emoji_alts(node)
    node.css('img.emoji').map { |img| img['alt'] }
  end

  describe 'replacement' do
    # #91: the spaces around an emoji used to be dropped
    it 'keeps the spaces around an emoji' do
      body = render('<p>Hello world! :smile: This is a test.</p>')
      expect(body.at('p').text).to eq('Hello world!  This is a test.')
      expect(body.at('img').previous_sibling.text).to end_with(' ')
      expect(body.at('img').next_sibling.text).to start_with(' ')
    end

    it 'keeps the space between two emoji' do
      body = render('<p>:smile: :tada:</p>')
      expect(body.at('p').children.map { |node| node.text? ? node.text : node['alt'] })
        .to eq([':smile:', ' ', ':tada:'])
    end

    it 'replaces emoji markup in text nodes' do
      expect(emoji_alts(render('<p>hi :smile:</p>'))).to eq([':smile:'])
    end

    it 'renders an image with the GitHub emoji url' do
      img = render('<p>:smile:</p>').at('img')
      expect(img['src']).to eq('https://github.githubassets.com/images/icons/emoji/unicode/1f604.png')
    end

    it 'keeps the unicode character as fallback' do
      expect(render('<p>:smile:</p>').at('img')['raw']).to eq('😄')
    end

    it 'supports aliases with + and -' do
      expect(emoji_alts(render('<p>:+1: :-1:</p>'))).to eq([':+1:', ':-1:'])
    end

    it 'replaces adjacent emoji' do
      expect(emoji_alts(render('<p>:smile::tada:</p>'))).to eq([':smile:', ':tada:'])
    end

    it 'replaces emoji at the start and end of text' do
      expect(emoji_alts(render('<p>:tada: middle :smile:</p>'))).to eq([':tada:', ':smile:'])
    end

    it 'keeps the surrounding text' do
      expect(render('<p>a :smile: b</p>').at('p').text).to eq('a  b')
    end

    it 'leaves unknown aliases as text' do
      body = render('<p>:not_an_emoji:</p>')
      expect([body.at('img'), body.at('p').text]).to eq([nil, ':not_an_emoji:'])
    end

    it 'finds emoji right after an unknown alias' do
      expect(emoji_alts(render('<p>:nope:smile:</p>'))).to eq([':smile:'])
    end

    it 'does not replace escaped markup' do
      expect(render('<p>\:smile:</p>').at('img')).to be_nil
    end

    it 'escapes the text around replaced emoji' do
      p = render('<p>&lt;b&gt; :smile:</p>').at('p')
      expect([p.at('b'), p.text]).to eq([nil, '<b> '])
    end

    it 'works on fragments of pages without layout' do
      html = processor.on_handle_html('<p>frag :tada:</p>')
      expect(emoji_alts(parse_html(html))).to eq([':tada:'])
    end

    it 'does not wrap fragments into a document' do
      expect(processor.on_handle_html('<p>:tada:</p>')).not_to include('<body')
    end
  end

  describe 'skipped content' do
    it 'does not touch attribute values' do
      p = render('<p title="see :smile: here">attr</p>').at('p')
      expect([p['title'], p.at('img')]).to eq(['see :smile: here', nil])
    end

    it 'skips <code> by default' do
      expect(render('<code>:smile:</code>').at('code').text).to eq(':smile:')
    end

    it 'skips scripts, styles and textareas' do
      body = render('<script>":smile:"</script><style>/*:smile:*/</style><textarea>:smile:</textarea>')
      expect(body.css('img')).to be_empty
    end

    it 'skips nodes matching a configured exclude selector' do
      body = render('<pre>:smile:</pre><p>:tada:</p>', with: configured('exclude' => 'code, pre'))
      expect(emoji_alts(body)).to eq([':tada:'])
    end

    it 'replaces inside <code> when exclude is empty' do
      body = render('<code>:smile:</code>', with: configured('exclude' => ''))
      expect(emoji_alts(body)).to eq([':smile:'])
    end
  end

  describe 'configuration' do
    it 'uses a custom css class' do
      body = render('<p>:smile:</p>', with: configured('css' => { 'class' => 'my-emoji' }))
      expect(body.at('img')['class']).to eq('my-emoji')
    end

    it 'uses a custom image source' do
      body = render('<p>:smile:</p>', with: configured('src' => 'https://cdn.example/emoji/'))
      expect(body.at('img')['src']).to eq('https://cdn.example/emoji/unicode/1f604.png')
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
  end
end
