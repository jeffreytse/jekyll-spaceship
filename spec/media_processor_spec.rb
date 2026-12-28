# frozen_string_literal: true

require 'jekyll'
require 'jekyll-spaceship'
require 'jekyll-spaceship/processors/media-processor'

RSpec.describe Jekyll::Spaceship::MediaProcessor do
  def render(src)
    html = %(<img src="#{src}" alt="Portrait" data-pswp-caption="Alice">)
    Nokogiri::HTML(subject.on_handle_html(html))
  end

  it 'preserves AVIF images and their metadata' do
    image = render('/photos/alice.avif').at_css('img')
    expect(image['src']).to eq('/photos/alice.avif')
    expect(image['alt']).to eq('Portrait')
    expect(image['data-pswp-caption']).to eq('Alice')
  end

  it 'ignores audio and video extensions embedded in an image URL' do
    %w[/photos/track.midnight.png /photos/picture.mov.jpg /photos/a.jpg?file=clip.avi].each do |src|
      expect(render(src).at_css('img')['src']).to eq(src)
    end
  end

  it 'keeps video options and matches the entire audio extension' do
    video = render('/clips/story.avi?width=320').at_css('video source')
    expect(video['src']).to eq('/clips/story.avi?width=320')
    expect(render('/clips/song.midi#t=1').at_css('audio')['id']).to eq('media-song.midi')
  end
end
