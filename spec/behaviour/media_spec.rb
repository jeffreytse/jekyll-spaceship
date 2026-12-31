# frozen_string_literal: true

# README "5. Media Usage".
RSpec.describe 'Media usage (README)' do
  def iframe(markdown, **options)
    render_page(markdown, **options).at('iframe')
  end

  describe 'Youtube' do
    it 'embeds a watch link' do
      frame = iframe("![](https://www.youtube.com/watch?v=Ptk_1Dc2iPY)\n")
      expect(frame['src']).to eq('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY')
    end

    it 'applies width and height given after the video id' do
      frame = iframe("![](//www.youtube.com/watch?v=Ptk_1Dc2iPY?width=800&height=500)\n")
      expect([frame['width'], frame['height']]).to eq(%w(800 500))
      expect(frame['src']).to start_with('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY')
      expect(frame['src']).not_to include('v=')
    end

    it 'applies width and height given as regular query parameters' do
      frame = iframe("![](https://www.youtube.com/watch?v=Ptk_1Dc2iPY&width=800&height=500)\n")
      expect([frame['width'], frame['height']]).to eq(%w(800 500))
    end
  end

  describe 'Vimeo' do
    it 'embeds a video link' do
      expect(iframe("![](https://vimeo.com/263856289)\n")['src'])
        .to eq('https://player.vimeo.com/video/263856289?dnt=1')
    end

    it 'applies width and height' do
      frame = iframe("![](https://vimeo.com/263856289?width=500&height=320)\n")
      expect([frame['width'], frame['height']]).to eq(%w(500 320))
    end
  end

  describe 'DailyMotion' do
    it 'embeds a dailymotion.com link with options' do
      frame = iframe("![](https://www.dailymotion.com/video/x7tfyq3?width=100%&height=400&autoplay=1)\n")
      expect([frame['src'].split('?').first, frame['width'], frame['height']])
        .to eq(['https://www.dailymotion.com/embed/video/x7tfyq3', '100%', '400'])
    end

    it 'embeds a dai.ly short link' do
      expect(iframe("![](https://dai.ly/x7tgcev?width=100%&height=400)\n")['src'])
        .to start_with('https://www.dailymotion.com/embed/video/x7tgcev')
    end
  end

  describe 'Spotify' do
    it 'embeds a track' do
      frame = iframe("![](http://open.spotify.com/track/4Dg5moVCTqxAb7Wr8Dq2T5)\n")
      expect([frame['src'], frame['height']])
        .to eq(['https://open.spotify.com/embed/track/4Dg5moVCTqxAb7Wr8Dq2T5', '80'])
    end

    it 'embeds a podcast episode' do
      frame = iframe("![](https://open.spotify.com/episode/31AxcwYdjsFtStds5JVWbT)\n")
      expect([frame['src'], frame['height']])
        .to eq(['https://open.spotify.com/embed/episode/31AxcwYdjsFtStds5JVWbT', '152'])
    end
  end

  describe 'SoundCloud' do
    let(:url) { 'https://soundcloud.com/aviciiofficial/preview-avicii-vs-lenny' }

    it 'embeds the player for the track url' do
      expect(iframe("![](#{url})\n")['src'])
        .to eq('https://w.soundcloud.com/player/?url=https%3A%2F%2Fsoundcloud.com%2Faviciiofficial%2Fpreview-avicii-vs-lenny')
    end
  end

  describe 'GitHub Gist' do
    it 'embeds the gist script, optionally for one file' do
      doc = render_page(<<~MD)
        ![](https://gist.github.com/octocat/6cad326836d38bd3a7ae)

        ![](https://gist.github.com/octocat/6cad326836d38bd3a7ae?file=hello_world.rb)
      MD
      expect(doc.css('div.media > script').map { |s| s['src'] }).to eq([
        'https://gist.github.com/octocat/6cad326836d38bd3a7ae.js',
        'https://gist.github.com/octocat/6cad326836d38bd3a7ae.js?file=hello_world.rb'
      ])
    end
  end

  describe 'CodePen' do
    it 'embeds a pen' do
      frame = iframe("![](https://codepen.io/chriscoyier/pen/gfdDu?height=400)\n")
      expect([frame['src'], frame['height']])
        .to eq(['https://codepen.io/chriscoyier/embed/gfdDu?default-tab=result', '400'])
    end
  end

  describe 'CodeSandbox' do
    it 'embeds a sandbox' do
      expect(iframe("![](https://codesandbox.io/s/new)\n")['src'])
        .to eq('https://codesandbox.io/embed/new')
    end
  end

  describe 'Loom' do
    it 'embeds a shared video' do
      expect(iframe("![](https://www.loom.com/share/0281766fa2d04bb788eaf19e65135184)\n")['src'])
        .to eq('https://www.loom.com/embed/0281766fa2d04bb788eaf19e65135184')
    end
  end

  describe 'Bilibili' do
    it 'embeds a video' do
      expect(iframe("![](https://www.bilibili.com/video/BV1GJ411x7h7)\n")['src'])
        .to eq('https://player.bilibili.com/player.html?bvid=BV1GJ411x7h7')
    end
  end

  describe 'asciinema' do
    it 'embeds the player script' do
      script = render_page("![](https://asciinema.org/a/335480)\n").at('script#asciicast-335480')
      expect([script['src'], script.key?('async')]).to eq(['https://asciinema.org/a/335480.js', true])
    end
  end

  describe 'General Video' do
    it 'embeds webm, ogv and mp4 links as <video>' do
      doc = render_page(<<~MD)
        ![](//www.html5rocks.com/en/tutorials/video/basics/devstories.webm)

        ![](//techslides.com/demos/sample-videos/small.ogv?loop=1)

        ![](//techslides.com/demos/sample-videos/small.mp4?width=400)
      MD
      expect(doc.css('video source').map { |s| s['src'] }).to eq([
        '//www.html5rocks.com/en/tutorials/video/basics/devstories.webm',
        '//techslides.com/demos/sample-videos/small.ogv',
        '//techslides.com/demos/sample-videos/small.mp4'
      ])
      expect(doc.css('video').map { |v| v['width'] }).to eq([nil, nil, '400'])
    end

    it 'adds controls and a download fallback link' do
      video = render_page("![](//techslides.com/demos/sample-videos/small.mp4)\n").at('video')
      expect([video.key?('controls'), video.at('a')['href']])
        .to eq([true, '//techslides.com/demos/sample-videos/small.mp4'])
    end
  end

  describe 'General Audio' do
    it 'embeds an mp3 link as <audio>' do
      audio = render_page("![](//www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3)\n").at('audio')
      expect([audio['src'], audio.key?('autoplay')])
        .to eq(['//www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3', false])
    end

    it 'supports autoplay and loop' do
      audio = render_page("![](//www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3?autoplay=1&loop=1)\n").at('audio')
      expect([audio.key?('autoplay'), audio.key?('loop')]).to eq([true, true])
    end
  end

  describe 'Reference-style links' do
    it 'embeds media referenced by name' do
      frame = iframe("![][video]\n\n[video]: https://vimeo.com/263856289\n")
      expect(frame['src']).to eq('https://player.vimeo.com/video/263856289?dnt=1')
    end
  end

  describe 'default attributes' do
    let(:frame) { iframe("![](https://vimeo.com/263856289)\n") }

    it 'uses the documented defaults' do
      expect(frame.to_h.slice('id', 'class', 'width', 'height', 'style', 'allow')).to eq(
        'id' => 'media-263856289', 'class' => 'media', 'width' => '100%', 'height' => '350',
        'style' => 'max-width: 600px;outline: none;border: 0', 'allow' => 'encrypted-media; picture-in-picture; fullscreen'
      )
    end

    it 'can be configured' do
      frame = iframe("![](https://vimeo.com/263856289)\n",
                     config: { 'media-processor' => { 'default' => { 'class' => 'video', 'height' => 200 } } })
      expect([frame['class'], frame['height']]).to eq(%w(video 200))
    end
  end

  it 'leaves ordinary images alone' do
    img = render_page("![logo](https://example.com/logo.png)\n").at('img')
    expect([img['src'], img['alt']]).to eq(['https://example.com/logo.png', 'logo'])
  end
end
