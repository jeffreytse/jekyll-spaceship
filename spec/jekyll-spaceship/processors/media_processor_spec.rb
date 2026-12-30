# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::MediaProcessor do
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

  # Render an image whose src is the media link, as markdown `![](src)` does.
  def render(src, title: nil)
    title_attr = title ? " title=\"#{CGI.escapeHTML(title)}\"" : ''
    process_html(processor, "<p><img src=\"#{CGI.escapeHTML(src)}\"#{title_attr}></p>")
  end

  def iframe(src, **opts)
    render(src, **opts).at('iframe')
  end

  describe 'youtube' do
    it 'embeds watch?v= links' do
      expect(iframe('https://www.youtube.com/watch?v=Ptk_1Dc2iPY')['src'])
        .to eq('https://www.youtube.com/embed/Ptk_1Dc2iPY')
    end

    it 'embeds embed/ links' do
      expect(iframe('http://www.youtube.com/embed/w-m_yZCLF5Q')['src'])
        .to eq('https://www.youtube.com/embed/w-m_yZCLF5Q')
    end

    it 'embeds youtu.be short links' do
      expect(iframe('//youtu.be/mEP3YXaSww8')['src'])
        .to eq('https://www.youtube.com/embed/mEP3YXaSww8')
    end

    it 'uses the video id in the element id' do
      expect(iframe('https://www.youtube.com/watch?v=Ptk_1Dc2iPY')['id'])
        .to eq('media-Ptk_1Dc2iPY')
    end

    it 'does not forward the v parameter to the embed url' do
      expect(iframe('https://www.youtube.com/watch?v=Ptk_1Dc2iPY&width=800')['src'])
        .to eq('https://www.youtube.com/embed/Ptk_1Dc2iPY?width=800')
    end

    it 'keeps the privacy-enhanced youtube-nocookie.com domain' do
      expect(iframe('https://www.youtube-nocookie.com/embed/OvWuS0HNpJ4')['src'])
        .to eq('https://www.youtube-nocookie.com/embed/OvWuS0HNpJ4')
    end

    it 'embeds youtube.com links from youtube.com' do
      expect(iframe('https://www.youtube.com/watch?v=OvWuS0HNpJ4')['src'])
        .to eq('https://www.youtube.com/embed/OvWuS0HNpJ4')
    end

    it 'supports the README style "?v=ID?width=800&height=500"' do
      element = iframe('//www.youtube.com/watch?v=Ptk_1Dc2iPY?width=800&height=500')
      expect([element['width'], element['height']]).to eq(%w(800 500))
    end
  end

  describe 'vimeo' do
    it 'embeds video links with the player url' do
      expect(iframe('https://vimeo.com/263856289')['src'])
        .to eq('https://player.vimeo.com/video/263856289')
    end
  end

  describe 'dailymotion' do
    it 'embeds dailymotion.com/video links' do
      expect(iframe('https://www.dailymotion.com/video/x7tfyq3')['src'])
        .to eq('https://www.dailymotion.com/embed/video/x7tfyq3')
    end

    it 'embeds dai.ly short links' do
      expect(iframe('https://dai.ly/x7tgcev')['src'])
        .to eq('https://www.dailymotion.com/embed/video/x7tgcev')
    end
  end

  describe 'spotify' do
    it 'embeds tracks with a compact height' do
      element = iframe('http://open.spotify.com/track/4Dg5moVCTqxAb7Wr8Dq2T5')
      expect([element['src'], element['height']])
        .to eq(['https://open.spotify.com/embed/track/4Dg5moVCTqxAb7Wr8Dq2T5', '80'])
    end

    it 'embeds podcast episodes' do
      element = iframe('https://open.spotify.com/episode/31AxcwYdjsFtStds5JVWbT')
      expect([element['src'], element['height']])
        .to eq(['https://open.spotify.com/embed/episode/31AxcwYdjsFtStds5JVWbT', '152'])
    end
  end

  describe 'soundcloud' do
    let(:link) { '//soundcloud.com/aviciiofficial/preview-avicii-vs-lenny' }

    it 'embeds the track id found in the soundcloud page' do
      stub_http("https:#{link}", body: '<meta content="soundcloud://sounds:12345">')
      expect(iframe(link)['src']).to eq(
        'https://w.soundcloud.com/player/?url=https%3A//api.soundcloud.com/tracks/12345'
      )
    end

    it 'leaves the image alone when the page cannot be fetched' do
      stub_http("https:#{link}", body: 'gone', status: 404)
      doc = nil
      expect(logged { doc = render(link) }).to match(/gone/)
      expect(doc.at('iframe')).to be_nil
    end
  end

  describe 'github gist' do
    let(:link) { 'https://gist.github.com/octocat/6cad326836d38bd3a7ae' }

    it 'embeds the gist script inside a wrapper' do
      wrapper = render(link).at('div')
      expect([wrapper['id'], wrapper['class']]).to eq(%w(media-6cad326836d38bd3a7ae media))
      expect(wrapper.at('script')['src'])
        .to eq('https://gist.github.com/octocat/6cad326836d38bd3a7ae.js')
    end

    it 'embeds one file of the gist' do
      expect(render("#{link}?file=hello_world.rb").at('script')['src'])
        .to eq('https://gist.github.com/octocat/6cad326836d38bd3a7ae.js?file=hello_world.rb')
    end

    it 'sets id, class and style on the wrapper, not on the script url' do
      doc = render("#{link}?id=my-gist&class=code&style=color:red")
      wrapper = doc.at('div')
      expect([wrapper['id'], wrapper['class'], wrapper['style']]).to eq(%w(my-gist code color:red))
      expect(doc.at('script')['src']).to eq('https://gist.github.com/octocat/6cad326836d38bd3a7ae.js')
    end

    it 'escapes the file name' do
      doc = render("#{link}?file=" + CGI.escape('a"><script>alert(1)</script>'))
      expect(doc.css('script').size).to eq(1)
      expect(doc.at('script')['src']).to include('file=a%22%3E%3Cscript%3E')
    end

    it 'leaves gist profile and non gist links alone' do
      %w[https://gist.github.com/octocat https://gist.github.com/octocat/not-a-gist
         https://github.com/octocat/6cad326836d38bd3a7ae].each do |src|
        expect(render(src).at('img')['src']).to eq(src)
      end
    end
  end

  describe 'codepen' do
    it 'embeds pens with the result tab' do
      element = iframe('https://codepen.io/chriscoyier/pen/gfdDu')
      expect([element['src'], element['id']])
        .to eq(['https://codepen.io/chriscoyier/embed/gfdDu?default-tab=result', 'media-gfdDu'])
    end

    it 'forwards options to the embed url' do
      element = iframe('https://codepen.io/chriscoyier/pen/gfdDu?default-tab=html&height=500')
      expect([element['src'], element['height']])
        .to eq(['https://codepen.io/chriscoyier/embed/gfdDu?default-tab=html&height=500', '500'])
    end

    it 'leaves non pen links alone' do
      %w[https://codepen.io/chriscoyier https://codepen.io/trending].each do |src|
        expect(render(src).at('img')['src']).to eq(src)
      end
    end
  end

  describe 'codesandbox' do
    it 'embeds /s/ sandbox links' do
      expect(iframe('https://codesandbox.io/s/new')['src']).to eq('https://codesandbox.io/embed/new')
    end

    it 'embeds /p/sandbox/ links' do
      expect(iframe('https://codesandbox.io/p/sandbox/react-new-x7d2f?width=500')['src'])
        .to eq('https://codesandbox.io/embed/react-new-x7d2f?width=500')
    end

    it 'leaves other codesandbox pages alone' do
      expect(render('https://codesandbox.io/dashboard').at('img')['src'])
        .to eq('https://codesandbox.io/dashboard')
    end
  end

  describe 'loom' do
    it 'embeds shared videos' do
      expect(iframe('https://www.loom.com/share/0281766fa2d04bb788eaf19e65135184')['src'])
        .to eq('https://www.loom.com/embed/0281766fa2d04bb788eaf19e65135184')
    end

    it 'leaves other loom pages alone' do
      expect(render('https://www.loom.com/pricing.png').at('img')['src'])
        .to eq('https://www.loom.com/pricing.png')
    end
  end

  describe 'bilibili' do
    it 'embeds videos with the player url' do
      expect(iframe('https://www.bilibili.com/video/BV1GJ411x7h7')['src'])
        .to eq('https://player.bilibili.com/player.html?bvid=BV1GJ411x7h7')
    end

    it 'keeps the bvid and forwards options' do
      element = iframe('https://www.bilibili.com/video/BV1GJ411x7h7/?autoplay=0&height=500')
      expect([element['src'], element['height'], element['id']]).to eq([
        'https://player.bilibili.com/player.html?bvid=BV1GJ411x7h7&autoplay=0&height=500',
        '500', 'media-BV1GJ411x7h7'
      ])
    end

    it 'leaves non video links alone' do
      expect(render('https://www.bilibili.com/anime/cover.png').at('img')['src'])
        .to eq('https://www.bilibili.com/anime/cover.png')
    end
  end

  describe 'asciinema' do
    it 'embeds the player script' do
      wrapper = render('https://asciinema.org/a/335480').at('div')
      script = wrapper.at('script')
      expect([wrapper['id'], script['src'], script['id'], script.key?('async')])
        .to eq(['media-335480', 'https://asciinema.org/a/335480.js', 'asciicast-335480', true])
    end

    it 'supports alphanumeric recording ids' do
      expect(render('https://asciinema.org/a/bJMOlPe5F4mFLY0Rl6fiJSOp3').at('script')['id'])
        .to eq('asciicast-bJMOlPe5F4mFLY0Rl6fiJSOp3')
    end

    it 'leaves the recording thumbnail image alone' do
      %w[https://asciinema.org/a/335480.svg https://asciinema.org/a/335480.png].each do |src|
        expect(render(src).at('img')['src']).to eq(src)
      end
    end

    it 'escapes the wrapper attributes' do
      doc = render('https://asciinema.org/a/335480?class=' + CGI.escape('x" onclick="y'))
      expect([doc.at('div')['class'], doc.at('div').key?('onclick')]).to eq(['x" onclick="y', false])
    end
  end

  describe 'general audio' do
    %w(mp3 wav ogg mid midi aac wma).each do |ext|
      it "embeds .#{ext} files as <audio>" do
        expect(render("//x.com/song.#{ext}").at('audio')['src']).to eq("//x.com/song.#{ext}")
      end
    end

    it 'shows controls and a download link' do
      audio = render('//x.com/song.mp3').at('audio')
      expect([audio.key?('controls'), audio.at('a')['href']]).to eq([true, '//x.com/song.mp3'])
    end

    it 'supports autoplay and loop' do
      audio = render('//x.com/song.mp3?autoplay=1&loop=1').at('audio')
      expect([audio.key?('autoplay'), audio.key?('loop')]).to eq([true, true])
    end

    it 'hides the player with hidden' do
      expect(render('//x.com/song.mp3?hidden=1').at('audio')['style']).to include('display: none')
    end
  end

  describe 'general video' do
    %w(mp4 webm ogv avi flv mkv mov wmv 3gp).each do |ext|
      it "embeds .#{ext} files as <video>" do
        expect(render("//x.com/clip.#{ext}").at('video source')['src']).to eq("//x.com/clip.#{ext}")
      end
    end

    it 'supports autoplay and loop' do
      video = render('//x.com/clip.mp4?autoplay=1&loop=1').at('video')
      expect([video.key?('autoplay'), video.key?('loop')]).to eq([true, true])
    end

    it 'shows a poster image from the poster parameter' do
      video = render('/assets/clip.mp4?poster=/assets/clip.jpg&loop=1').at('video')
      expect(video['poster']).to eq('/assets/clip.jpg')
      expect(video.at('source')['src']).to eq('/assets/clip.mp4?loop=1')
    end

    it 'keeps a query string in the poster url' do
      video = render('/assets/clip.mp4?poster=' + CGI.escape('/thumb.jpg?v=2')).at('video')
      expect(video['poster']).to eq('/thumb.jpg?v=2')
      expect(video.at('source')['src']).to eq('/assets/clip.mp4')
    end

    it 'has no poster by default' do
      expect(render('/assets/clip.mp4').at('video').key?('poster')).to be(false)
    end

    it 'escapes the poster url' do
      video = render('/clip.mp4?poster=' + CGI.escape('/a.jpg" onerror="x')).at('video')
      expect(video['poster']).to eq('/a.jpg" onerror="x')
      expect(video.key?('onerror')).to be(false)
    end

    it 'puts the fallback link inside <video>, not inside <source>' do
      video = render('//x.com/clip.mp4').at('video')
      expect(video.at('source').children).to be_empty
      expect(video.at('> a')['href']).to eq('//x.com/clip.mp4')
    end
  end

  describe 'script embeds in paragraphs' do
    it 'replaces a paragraph holding only the link, so no <div> is inside a <p>' do
      doc = render('https://asciinema.org/a/335480')
      expect(doc.at('p')).to be_nil
      expect(doc.at('body > div > script')['src']).to eq('https://asciinema.org/a/335480.js')
    end

    it 'keeps the paragraph when it has other content' do
      doc = process_html(processor, '<p>See <img src="https://asciinema.org/a/335480"> here</p>')
      expect(doc.at('p').text).to include('See')
      expect(doc.at('script')['src']).to eq('https://asciinema.org/a/335480.js')
    end
  end

  describe 'attributes' do
    let(:link) { 'https://vimeo.com/263856289' }

    it 'uses the default size' do
      element = iframe(link)
      expect([element['width'], element['height']]).to eq(%w(100% 350))
    end

    it 'sets width and height from the query string' do
      element = iframe("#{link}?width=500&height=320")
      expect([element['width'], element['height']]).to eq(%w(500 320))
    end

    it 'forwards query parameters to the embed url' do
      expect(iframe("#{link}?width=500&autoplay=1")['src'])
        .to eq('https://player.vimeo.com/video/263856289?width=500&autoplay=1')
    end

    it 'overrides id, class and style from the query string' do
      element = iframe("#{link}?id=my-id&class=my-class&style=color:red")
      expect([element['id'], element['class'], element['style']])
        .to eq(['my-id', 'my-class', 'color:red'])
    end

    it 'substitutes {id} in a custom id' do
      expect(iframe("#{link}?id=video-{id}")['id']).to eq('video-263856289')
    end

    it 'sets frameborder from the query string' do
      expect(iframe("#{link}?frameborder=1")['frameborder']).to eq('1')
    end

    it 'sets allow from the query string' do
      expect(iframe("#{link}?allow=autoplay")['allow']).to eq('autoplay')
    end

    it 'uses the image title as the iframe title' do
      expect(iframe(link, title: 'My video')['title']).to eq('My video')
    end

    it 'escapes attribute values taken from markdown' do
      title = '"><script>alert(1)</script>'
      doc = render('https://www.youtube.com/watch?v=XA2WjJbmmoM', title: title)
      expect([doc.at('iframe')['title'], doc.at('script')]).to eq([title, nil])
    end

    it 'uses configured defaults' do
      processor = configured('default' => { 'height' => 200 })
      doc = process_html(processor, "<img src=\"#{link}\">")
      expect(doc.at('iframe')['height']).to eq('200')
    end
  end

  describe 'extension matching' do
    it 'keeps AVIF images and their metadata instead of treating .avi as video' do
      html = '<p><img src="/photos/alice.avif" alt="Portrait" data-pswp-caption="Alice"></p>'
      image = process_html(processor, html).at('img')
      expect(image['src']).to eq('/photos/alice.avif')
      expect(image['alt']).to eq('Portrait')
      expect(image['data-pswp-caption']).to eq('Alice')
    end

    it 'ignores audio and video extensions inside an image URL' do
      %w[/photos/track.midnight.png /photos/picture.mov.jpg /photos/a.jpg?file=clip.avi].each do |src|
        expect(render(src).at('img')['src']).to eq(src)
      end
    end

    it 'keeps video options and matches the whole audio extension' do
      expect(render('/clips/story.avi?width=320').at('video source')['src'])
        .to eq('/clips/story.avi?width=320')
      expect(render('/clips/song.midi#t=1').at('audio')['id']).to eq('media-song.midi')
    end
  end

  describe 'other images' do
    it 'leaves non media images untouched' do
      doc = render('https://x.com/picture.png', title: 'pic')
      expect(doc.at('img')['src']).to eq('https://x.com/picture.png')
    end

    it 'does not mark the page as handled' do
      render('https://x.com/picture.png')
      expect(processor.handled).to be false
    end

    it 'marks the page as handled when media was embedded' do
      render('https://vimeo.com/263856289')
      expect(processor.handled).to be true
    end
  end

  describe 'skip check' do
    it 'needs an image in html' do
      expect(['<IMG src="a">', '<p>x</p>'].map { |h| processor.html_may_apply?(h) }).to eq([true, false])
    end
  end
end
