# frozen_string_literal: true

# README "8. Emoji Usage".
RSpec.describe 'Emoji usage (README)' do
  def emojis(doc)
    doc.css('img.emoji')
  end

  it "emojifies content such as: it's raining :cat:s and :dog:s!" do
    doc = render_page("it's raining :cat:s and :dog:s!\n")
    expect(emojis(doc).map { |img| img['alt'] }).to eq([':cat:', ':dog:'])
  end

  it 'replaces :+1: in "I give this plugin two :+1:!"' do
    doc = render_page("I give this plugin two :+1:!\n")
    expect(squish(doc.at('p'))).to eq('I give this plugin two !')
    expect(emojis(doc).map { |img| img['title'] }).to eq([':+1:'])
  end

  it 'serves images from the GitHub CDN' do
    doc = render_page(":smile:\n")
    expect(emojis(doc).first['src'])
      .to eq('https://github.githubassets.com/images/icons/emoji/unicode/1f604.png')
  end

  it 'keeps the unicode character as fallback' do
    expect(emojis(render_page(":smile:\n")).first['raw']).to eq('😄')
  end

  it 'leaves emoji markup in code alone' do
    doc = render_page("`:smile:`\n")
    expect([emojis(doc).size, doc.at('code').text]).to eq([0, ':smile:'])
  end

  it 'leaves unknown names alone' do
    doc = render_page("Time is 10:30:00 and :not-an-emoji:\n")
    expect([emojis(doc).size, squish(doc.at('p'))]).to eq([0, 'Time is 10:30:00 and :not-an-emoji:'])
  end

  describe 'Emoji Customizing' do
    it 'serves images from a custom src' do
      doc = render_page(":smile:\n", config: { 'emoji-processor' => { 'src' => '/assets/images/emoji/' } })
      expect(emojis(doc).first['src']).to eq('/assets/images/emoji/unicode/1f604.png')
    end

    it 'serves images from a custom src written without a trailing slash, as in the README' do
      pending 'known bug: EmojiProcessor concatenates src and image path without a separator, ' \
              'producing "/assets/images/emojiunicode/1f604.png"'
      doc = render_page(":smile:\n", config: { 'emoji-processor' => { 'src' => '/assets/images/emoji' } })
      expect(emojis(doc).first['src']).to eq('/assets/images/emoji/unicode/1f604.png')
    end

    it 'uses a custom css class' do
      doc = render_page(":smile:\n", config: { 'emoji-processor' => { 'css' => { 'class' => 'icon' } } })
      expect(doc.at('img.icon')).not_to be_nil
    end
  end
end
