# frozen_string_literal: true

RSpec.describe 'figure captions in a site' do
  include SiteHelpers

  page = <<~MD
    ---
    layout: default
    ---
    ![A cat asleep](cat.png "My cat, Sunday afternoon")

    ![youtube](https://www.youtube.com/watch?v=XA2WjJbmmoM "A video")

    ![video](https://example.com/clip.mp4 "A clip")

    :smile:

    Inline ![dog](dog.png "Dog") image.
  MD

  context 'with the default processors' do
    before(:all) { @built = build_site({ 'index.md' => page }) }

    after(:all) { @built.cleanup }

    let(:html) { @built.html('index.html') }

    it 'turns the titled image into a figure' do
      figures = html.css('figure')
      expect(figures.size).to eq(1)
      expect(figures.first['class']).to eq('figure')
      expect(figures.first.at('img')['src']).to eq('cat.png')
      expect(figures.first.at('img')['title']).to be_nil
      expect(figures.first.at('figcaption').text).to eq('My cat, Sunday afternoon')
    end

    it 'leaves media embeds alone' do
      expect(html.at('iframe[src*="youtube-nocookie.com/embed/XA2WjJbmmoM"]').parent.name).not_to eq('figure')
      expect(html.at('video').ancestors.map(&:name)).not_to include('figure')
    end

    it 'leaves emoji and inline images alone' do
      expect(html.at('p > span.emoji').text).to eq('😄')
      expect(html.at('p > img[src="dog.png"]')['title']).to eq('Dog')
    end
  end

  context 'with emoji in a caption' do
    before(:all) do
      @built = build_site({ 'index.md' => "---\nlayout: default\n---\n![x](/img.png \"Caption :smile:\")\n" })
    end

    after(:all) { @built.cleanup }

    it 'emojifies the caption' do
      caption = @built.html('index.html').at('figure figcaption')
      expect([caption.text, caption.at('span.emoji')&.text]).to eq(['Caption 😄', '😄'])
    end

    it 'emojifies the caption in the image format' do
      built = build_site({ 'index.md' => "---\nlayout: default\n---\n![x](/img.png \"Caption :smile:\")\n" },
                         config: { 'jekyll-spaceship' => { 'emoji-processor' => { 'format' => 'image' } } })
      expect(built.html('index.html').at('figure figcaption img.emoji')['alt']).to eq('😄')
    ensure
      built&.cleanup
    end
  end

  context 'without the figure processor' do
    before(:all) do
      @built = build_site(
        {
          '_config.yml' => "jekyll-spaceship:\n  processors:\n    - media-processor\n",
          'index.md' => page
        }
      )
    end

    after(:all) { @built.cleanup }

    it 'keeps the image in its paragraph' do
      html = @built.html('index.html')
      expect(html.at('figure')).to be_nil
      expect(html.at('p > img[src="cat.png"]')['title']).to eq('My cat, Sunday afternoon')
    end
  end
end
