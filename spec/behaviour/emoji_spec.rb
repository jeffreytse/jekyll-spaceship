# frozen_string_literal: true

# README "8. Emoji Usage".
RSpec.describe 'Emoji usage (README)' do
  def emojis(doc)
    doc.css('span.emoji')
  end

  def images(doc)
    doc.css('img.emoji')
  end

  image = { 'emoji-processor' => { 'format' => 'image' } }

  it "emojifies content such as: it's raining :cat:s and :dog:s!" do
    doc = render_page("it's raining :cat:s and :dog:s!\n")
    expect(squish(doc.at('p'))).to eq("it’s raining 🐱s and 🐶s!")
  end

  it 'replaces :+1: in "I give this plugin two :+1:!" with its character' do
    doc = render_page("I give this plugin two :+1:!\n")
    expect(squish(doc.at('p'))).to eq('I give this plugin two 👍!')
    expect(emojis(doc).first.to_html).to eq('<span class="emoji" role="img" aria-label="thumbs up">👍</span>')
  end

  it 'loads no image' do
    expect(images(render_page(":smile: :+1:\n"))).to be_empty
  end

  it 'replaces a shortcode only where it starts a word' do
    text = 'key:x:y 12:30:00 std::one::two Hello:smile:world'
    doc = render_page("#{text} :+1::smile: :cat:s 中文:smile:中文\n")
    expect(squish(doc.at('p'))).to eq("#{text} 👍😄 🐱s 中文😄中文")
  end

  it 'leaves emoji markup in code, pre, kbd and samp alone' do
    doc = render_page("`:smile:`\n\n    :smile:\n\n<kbd>:smile:</kbd> <samp>:smile:</samp>\n")
    expect([emojis(doc).size, doc.css('code, kbd, samp').map(&:text)])
      .to eq([0, [':smile:', ":smile:\n", ':smile:', ':smile:']])
  end

  it 'leaves emoji markup in math alone' do
    doc = render_page("$f:x:y$ and $$a :smile: b$$\n")
    expect(emojis(doc).size).to eq(0)
  end

  it 'leaves unknown names alone' do
    doc = render_page("Time is 10:30:00 and :not-an-emoji:\n")
    expect([emojis(doc).size, squish(doc.at('p'))]).to eq([0, 'Time is 10:30:00 and :not-an-emoji:'])
  end

  it 'shows an escaped shortcode as text' do
    doc = render_page("\\:smile: shows :smile:\n")
    expect(squish(doc.at('p'))).to eq(':smile: shows 😄')
  end

  describe 'Emoji Customizing' do
    it 'renders images with format: image, served from the GitHub CDN' do
      img = images(render_page("I give this plugin two :+1:!\n", config: image)).first
      expect(img.to_html).to eq(
        '<img class="emoji" src="https://github.githubassets.com/images/icons/emoji/unicode/1f44d.png" ' \
        'alt="👍" title=":+1:" width="20" height="20" loading="lazy" decoding="async" ' \
        'style="height: 1em; width: auto; vertical-align: -0.1em;">'
      )
    end

    it 'serves images from a custom src written without a trailing slash, as in the README' do
      config = { 'emoji-processor' => { 'format' => 'image', 'src' => '/assets/images/emoji' } }
      expect(images(render_page(":smile:\n", config: config)).first['src']).to eq('/assets/images/emoji/unicode/1f604.png')
    end

    it 'serves images from a custom src with a trailing slash' do
      config = { 'emoji-processor' => { 'format' => 'image', 'src' => '/assets/images/emoji/' } }
      expect(images(render_page(":smile:\n", config: config)).first['src']).to eq('/assets/images/emoji/unicode/1f604.png')
    end

    it 'uses src only for images' do
      doc = render_page(":smile:\n", config: { 'emoji-processor' => { 'src' => '/assets/images/emoji' } })
      expect([images(doc).size, emojis(doc).size]).to eq([0, 1])
    end

    it 'uses a custom css class' do
      doc = render_page(":smile:\n", config: { 'emoji-processor' => { 'css' => { 'class' => 'icon' } } })
      expect(doc.at('span.icon')).not_to be_nil
    end

    it 'skips the selectors of exclude, on top of code' do
      config = { 'emoji-processor' => { 'exclude' => '.no-emoji, blockquote' } }
      doc = render_page("> :smile:\n\n:tada: `:smile:`\n{: .no-emoji}\n\n:+1:\n", config: config)
      expect(emojis(doc).map(&:text)).to eq(%w[👍])
    end
  end
end
