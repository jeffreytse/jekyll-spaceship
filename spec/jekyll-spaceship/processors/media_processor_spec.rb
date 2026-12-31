# frozen_string_literal: true

require 'base64'
require 'digest'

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
  def render(src, title: nil, alt: nil)
    title_attr = title ? " title=\"#{CGI.escapeHTML(title)}\"" : ''
    alt_attr = alt ? " alt=\"#{CGI.escapeHTML(alt)}\"" : ''
    process_html(processor, "<p><img src=\"#{CGI.escapeHTML(src)}\"#{alt_attr}#{title_attr}></p>")
  end

  def iframe(src, **opts)
    render(src, **opts).at('iframe')
  end

  describe 'youtube' do
    it 'embeds watch?v= links' do
      expect(iframe('https://www.youtube.com/watch?v=Ptk_1Dc2iPY')['src'])
        .to eq('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY')
    end

    it 'embeds embed/ links' do
      expect(iframe('http://www.youtube.com/embed/w-m_yZCLF5Q')['src'])
        .to eq('https://www.youtube-nocookie.com/embed/w-m_yZCLF5Q')
    end

    it 'embeds youtu.be short links' do
      expect(iframe('//youtu.be/mEP3YXaSww8')['src'])
        .to eq('https://www.youtube-nocookie.com/embed/mEP3YXaSww8')
    end

    it 'uses the video id in the element id' do
      expect(iframe('https://www.youtube.com/watch?v=Ptk_1Dc2iPY')['id'])
        .to eq('media-Ptk_1Dc2iPY')
    end

    it 'does not forward the v parameter to the embed url' do
      expect(iframe('https://www.youtube.com/watch?v=Ptk_1Dc2iPY&width=800')['src'])
        .to eq('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY')
    end

    it 'keeps the privacy-enhanced youtube-nocookie.com domain' do
      expect(iframe('https://www.youtube-nocookie.com/embed/OvWuS0HNpJ4')['src'])
        .to eq('https://www.youtube-nocookie.com/embed/OvWuS0HNpJ4')
    end

    it 'embeds youtube.com links from youtube.com without privacy' do
      expect(process_html(configured('privacy' => false), '<img src="https://www.youtube.com/watch?v=OvWuS0HNpJ4">').at('iframe')['src'])
        .to eq('https://www.youtube.com/embed/OvWuS0HNpJ4')
    end

    it 'embeds youtube.com links from youtube-nocookie.com with privacy' do
      expect(iframe('https://www.youtube.com/watch?v=OvWuS0HNpJ4')['src'])
        .to eq('https://www.youtube-nocookie.com/embed/OvWuS0HNpJ4')
    end

    it 'supports the README style "?v=ID?width=800&height=500"' do
      element = iframe('//www.youtube.com/watch?v=Ptk_1Dc2iPY?width=800&height=500')
      expect([element['width'], element['height']]).to eq(%w(800 500))
    end
  end

  describe 'vimeo' do
    it 'embeds video links with the player url' do
      expect(iframe('https://vimeo.com/263856289')['src'])
        .to eq('https://player.vimeo.com/video/263856289?dnt=1')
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

    it 'embeds the player for the track url, with a compact height' do
      element = iframe(link)
      expect([element['src'], element['height']]).to eq([
        'https://w.soundcloud.com/player/?url=https%3A%2F%2Fsoundcloud.com%2Faviciiofficial%2Fpreview-avicii-vs-lenny',
        '125'
      ])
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

    it 'forwards the default tab to the embed url, and not the size' do
      element = iframe('https://codepen.io/chriscoyier/pen/gfdDu?default-tab=html&height=500')
      expect([element['src'], element['height']])
        .to eq(['https://codepen.io/chriscoyier/embed/gfdDu?default-tab=html', '500'])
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
        .to eq('https://codesandbox.io/embed/react-new-x7d2f')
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

    it 'keeps the bvid and forwards player options' do
      element = iframe('https://www.bilibili.com/video/BV1GJ411x7h7/?autoplay=0&height=500')
      expect([element['src'], element['height'], element['id']]).to eq([
        'https://player.bilibili.com/player.html?bvid=BV1GJ411x7h7&autoplay=0',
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
      expect(video.at('source')['src']).to eq('/assets/clip.mp4')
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

    it 'forwards player parameters to the embed url, and not the size' do
      expect(iframe("#{link}?width=500&autoplay=1")['src'])
        .to eq('https://player.vimeo.com/video/263856289?autoplay=1&dnt=1&muted=1')
    end

    it 'overrides id, class and style from the query string' do
      element = iframe("#{link}?id=my-id&class=my-class&style=color:red")
      expect([element['id'], element['class'], element['style']])
        .to eq(['my-id', 'my-class', 'color:red;border: 0'])
    end

    it 'substitutes {id} in a custom id' do
      expect(iframe("#{link}?id=video-{id}")['id']).to eq('video-263856289')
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

    it 'keeps video options out of the url and matches the whole audio extension' do
      expect(render('/clips/story.avi?width=320').at('video source')['src'])
        .to eq('/clips/story.avi')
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

  describe 'urls that URI cannot parse' do
    it 'escapes a non-ASCII file path instead of failing' do
      expect(render('/media/vidéo.mp4').at('video source')['src']).to eq('/media/vid%C3%A9o.mp4')
    end

    it 'escapes a file path holding a space' do
      expect(render('/media/my clip.mp4').at('video source')['src']).to eq('/media/my%20clip.mp4')
    end

    it 'keeps the escaped path in the download link' do
      expect(render('/media/my clip.mp3').at('audio a')['href']).to eq('/media/my%20clip.mp3')
    end

    it 'does not fail on a malformed query string' do
      expect(iframe('https://www.youtube.com/watch?v=abc&x=%ZZ')['src']).to start_with('https://www.youtube-nocookie.com/embed/abc')
    end

    it 'warns once and leaves the image when the url cannot be handled' do
      src = 'http://[bad/clip.mp4'
      doc = nil
      log = logged { doc = process_html(processor, "<p><img src=\"#{src}\"><img src=\"#{src}\"></p>") }
      expect(doc.css('img').size).to eq(2)
      expect(log.lines.grep(/\[bad/).size).to eq(1)
    end
  end

  describe 'iframe titles' do
    let(:link) { 'https://www.youtube.com/watch?v=Ptk_1Dc2iPY' }

    it 'uses the alt text without a title' do
      expect(iframe(link, alt: 'A talk')['title']).to eq('A talk')
    end

    it 'prefers the title to the alt text' do
      expect(iframe(link, alt: 'alt', title: 'Title')['title']).to eq('Title')
    end

    it 'names the provider without a title or alt text' do
      expect(iframe(link)['title']).to eq('YouTube video')
      expect(iframe('https://open.spotify.com/track/4Dg5moVCTqxAb7Wr8Dq2T5')['title']).to eq('Spotify player')
    end

    it 'never emits an empty title' do
      expect(iframe(link, alt: ' ', title: '')['title']).to eq('YouTube video')
    end
  end

  describe 'video size' do
    it 'sets width and height on <video>, not on its url' do
      video = render('//x.com/clip.mp4?width=400&height=300').at('video')
      expect([video['width'], video['height'], video.at('source')['src']]).to eq(['400', '300', '//x.com/clip.mp4'])
    end

    it 'puts a relative width in the style' do
      video = render('//x.com/clip.mp4?width=100%').at('video')
      expect([video.key?('width'), video['style']]).to match([false, include('width: 100%')])
    end

    it 'keeps width out of an audio url' do
      expect(render('//x.com/song.mp3?width=300').at('audio')['src']).to eq('//x.com/song.mp3')
    end
  end

  describe 'options are not sent to the provider' do
    it 'keeps presentational options out of the embed url' do
      src = 'https://vimeo.com/263856289?id=v&class=c&style=s&width=1&height=2&frameborder=0&allow=fullscreen&hidden=1&poster=p'
      expect(iframe(src)['src']).to eq('https://player.vimeo.com/video/263856289?dnt=1')
    end

    it 'keeps the parameters the provider needs' do
      expect(iframe('https://www.youtube.com/watch?v=Ptk_1Dc2iPY&t=42&list=PL1&width=800')['src'])
        .to eq('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY?list=PL1&start=42')
    end

    it 'keeps options out of a file url' do
      src = '//x.com/clip.mp4?autoplay=1&loop=1&hidden=1&class=c&style=s&allow=autoplay&frameborder=0&file=x&default-tab=y&v=2'
      expect(render(src).at('video source')['src']).to eq('//x.com/clip.mp4?v=2')
    end

    it 'does not send codepen options to other providers' do
      expect(iframe('https://vimeo.com/263856289?default-tab=html&file=a.rb')['src'])
        .to eq('https://player.vimeo.com/video/263856289?dnt=1')
    end
  end

  describe 'repeated media' do
    let(:link) { 'https://www.youtube.com/watch?v=Ptk_1Dc2iPY' }

    it 'suffixes the id of a repeat' do
      doc = process_html(processor, "<p><img src=\"#{link}\"></p><p><img src=\"#{link}\"></p><p><img src=\"#{link}\"></p>")
      expect(doc.css('iframe').map { |f| f['id'] }).to eq(%w(media-Ptk_1Dc2iPY media-Ptk_1Dc2iPY-2 media-Ptk_1Dc2iPY-3))
    end

    it 'keeps an explicit id' do
      doc = process_html(processor, "<p><img src=\"#{link}?id=a\"></p><p><img src=\"#{link}?id=a\"></p>")
      expect(doc.css('iframe').map { |f| f['id'] }).to eq(%w(a a))
    end

    it 'starts again on the next page' do
      2.times { expect(iframe(link)['id']).to eq('media-Ptk_1Dc2iPY') }
    end
  end

  describe 'vimeo unlisted videos' do
    it 'keeps the privacy hash' do
      expect(iframe('https://vimeo.com/263856289/abcdef1234')['src'])
        .to eq('https://player.vimeo.com/video/263856289?h=abcdef1234&dnt=1')
    end
  end

  describe 'host matching' do
    it 'leaves look-alike hosts alone' do
      %w[https://notyoutube.example.com/watch?v=Ptk_1Dc2iPY
         https://example.com/?u=https://www.youtube.com/watch?v=Ptk_1Dc2iPY
         https://evil.com/vimeo.com/263856289
         https://notvimeo.com/263856289
         https://example.com/www.dailymotion.com/video/x7tfyq3
         https://notopen.spotify.com/track/4Dg5moVCTqxAb7Wr8Dq2T5
         https://example.com/gist.github.com/octocat/6cad326836d38bd3a7ae
         https://mycodepen.io/chriscoyier/pen/gfdDu
         https://xcodesandbox.io/s/new
         https://example.com/loom.com/share/0281766fa2d04bb788eaf19e65135184
         https://fakebilibili.com/video/BV1GJ411x7h7
         https://evilasciinema.org/a/335480
         https://notsoundcloud.com/user/track].each do |src|
        expect(render(src).at('iframe, script, video, audio')).to be_nil, src
      end
    end

    it 'matches hosts case-insensitively and keeps the id case' do
      expect(iframe('https://WWW.YOUTUBE.COM/watch?v=Ptk_1Dc2iPY')['src'])
        .to eq('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY')
    end

    it 'matches file extensions case-insensitively' do
      expect(render('/media/CLIP.MP4').at('video source')['src']).to eq('/media/CLIP.MP4')
      expect(render('/media/SONG.Mp3').at('audio')['src']).to eq('/media/SONG.Mp3')
    end
  end

  describe 'soundcloud without a network call' do
    it 'embeds the player for the track url' do
      expect(Net::HTTP).not_to receive(:get_response)
      expect(iframe('//soundcloud.com/aviciiofficial/preview-avicii-vs-lenny?width=400')['src']).to eq(
        'https://w.soundcloud.com/player/?url=https%3A%2F%2Fsoundcloud.com%2Faviciiofficial%2Fpreview-avicii-vs-lenny'
      )
    end

    it 'embeds a set' do
      expect(iframe('https://soundcloud.com/user/sets/a-set')['src'])
        .to eq('https://w.soundcloud.com/player/?url=https%3A%2F%2Fsoundcloud.com%2Fuser%2Fsets%2Fa-set')
    end
  end

  describe 'unsafe sources' do
    it 'does not embed a javascript: url' do
      doc = render('javascript:alert(1)//x.mp4')
      expect(doc.at('video, audio, a')).to be_nil
      expect(doc.to_html).not_to include('href="javascript:')
    end

    it 'does not embed other schemes' do
      %w[data:video/mp4;base64,AAAA/x.mp4 vbscript:x/y.mp3 file:///x.mp4].each do |src|
        expect(render(src).at('video, audio')).to be_nil, src
      end
    end

    it 'embeds relative file paths' do
      expect(render('clips/a.mp4').at('video source')['src']).to eq('clips/a.mp4')
    end

    it 'drops unknown allow features and warns once' do
      frame = nil
      log = logged { frame = iframe('https://vimeo.com/263856289?allow=autoplay;camera;fullscreen;microphone') }
      expect(frame['allow']).to eq('autoplay; fullscreen')
      expect(log.scan('camera').size).to eq(1)
    end
  end

  describe 'script embeds inside a sentence' do
    it 'splits the paragraph so the embed sits between two paragraphs' do
      doc = process_html(processor, '<p>See <img src="https://asciinema.org/a/335480"> here</p>')
      body = doc.at('body')
      expect(body.element_children.map(&:name)).to eq(%w(p div p))
      expect(body.css('p').map(&:text)).to eq(['See ', ' here'])
      expect(doc.at('p div')).to be_nil
    end

    it 'leaves no empty paragraph' do
      doc = process_html(processor, '<p><img src="https://asciinema.org/a/335480"> after</p>')
      expect(doc.at('body').element_children.map(&:name)).to eq(%w(div p))
    end
  end

  describe 'iframe border' do
    it 'uses a border style, not frameborder' do
      frame = iframe('https://vimeo.com/263856289')
      expect([frame.key?('frameborder'), frame['style']]).to match([false, include('border: 0')])
    end

    it 'accepts the frameborder option' do
      frame = iframe('https://vimeo.com/263856289?frameborder=1')
      expect([frame.key?('frameborder'), frame['style']]).to eq([false, 'max-width: 600px;outline: none'])
    end
  end

  describe 'privacy' do
    it 'embeds youtube from youtube-nocookie.com by default' do
      expect(iframe('https://www.youtube.com/watch?v=Ptk_1Dc2iPY')['src'])
        .to eq('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY')
    end

    it 'asks vimeo not to track by default' do
      expect(iframe('https://vimeo.com/263856289')['src']).to eq('https://player.vimeo.com/video/263856289?dnt=1')
    end

    context 'when turned off' do
      subject(:processor) { configured('privacy' => false) }

      it 'embeds youtube from youtube.com and vimeo without dnt' do
        expect(iframe('https://www.youtube.com/watch?v=Ptk_1Dc2iPY')['src'])
          .to eq('https://www.youtube.com/embed/Ptk_1Dc2iPY')
        expect(iframe('https://vimeo.com/263856289')['src']).to eq('https://player.vimeo.com/video/263856289')
      end

      it 'keeps a youtube-nocookie.com link' do
        expect(iframe('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY')['src'])
          .to eq('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY')
      end
    end
  end

  describe 'loading' do
    it 'loads players lazily, and video and audio metadata first' do
      expect(iframe('https://vimeo.com/263856289')['loading']).to eq('lazy')
      expect(render('/a.mp4').at('video')['preload']).to eq('metadata')
      expect(render('/a.mp3').at('audio')['preload']).to eq('metadata')
    end

    context 'when eager' do
      subject(:processor) { configured('loading' => 'eager') }

      it 'leaves loading to the browser' do
        expect(iframe('https://vimeo.com/263856289').key?('loading')).to be(false)
        expect(render('/a.mp4').at('video').key?('preload')).to be(false)
      end
    end
  end

  describe 'more url forms' do
    def src(link)
      iframe(link)['src']
    end

    it 'embeds youtube shorts and live videos' do
      expect(src('https://www.youtube.com/shorts/Ptk_1Dc2iPY')).to eq('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY')
      expect(src('https://youtube.com/live/Ptk_1Dc2iPY?feature=share')).to eq('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY?feature=share')
    end

    it 'embeds youtube playlists' do
      expect(src('https://www.youtube.com/playlist?list=PLx0sYbCqOb8TBPRdmBHs5Iftvv9TPboYG'))
        .to eq('https://www.youtube-nocookie.com/embed/videoseries?list=PLx0sYbCqOb8TBPRdmBHs5Iftvv9TPboYG')
    end

    it 'keeps the list of a video in a playlist' do
      expect(src('https://www.youtube.com/watch?v=Ptk_1Dc2iPY&list=PL1')).to eq('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY?list=PL1')
    end

    it 'turns a youtube start time into seconds' do
      { 't=42' => 42, 't=42s' => 42, 't=1m2s' => 62, 'start=1h1m1s' => 3661, 'start=7' => 7 }.each do |time, seconds|
        expect(src("https://youtu.be/Ptk_1Dc2iPY?#{time}")).to eq("https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY?start=#{seconds}")
      end
    end

    it 'embeds every kind of spotify link, without the tracking parameter' do
      %w(album playlist show artist).each do |type|
        expect(src("https://open.spotify.com/#{type}/4aawyAB9vmqN3uQ7FjRGTy?si=abc"))
          .to eq("https://open.spotify.com/embed/#{type}/4aawyAB9vmqN3uQ7FjRGTy")
      end
      expect(src('https://open.spotify.com/intl-de/track/4Dg5moVCTqxAb7Wr8Dq2T5?si=x'))
        .to eq('https://open.spotify.com/embed/track/4Dg5moVCTqxAb7Wr8Dq2T5')
    end

    it 'embeds vimeo player, channel and group links' do
      %w(https://player.vimeo.com/video/263856289 https://vimeo.com/channels/staffpicks/263856289
         https://vimeo.com/groups/shortfilms/videos/263856289).each do |link|
        expect(src(link)).to eq('https://player.vimeo.com/video/263856289?dnt=1')
      end
    end

    it 'embeds bilibili av ids' do
      expect(src('https://www.bilibili.com/video/av170001')).to eq('https://player.bilibili.com/player.html?aid=170001')
    end
  end

  describe 'autoplay' do
    it 'allows autoplay and mutes a player' do
      frame = iframe('https://www.youtube.com/watch?v=Ptk_1Dc2iPY&autoplay=1')
      expect(frame['src']).to eq('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY?autoplay=1&mute=1')
      expect(frame['allow'].split('; ')).to include('autoplay')
    end

    it 'mutes vimeo with its own parameter' do
      expect(iframe('https://vimeo.com/263856289?autoplay=1')['src'])
        .to eq('https://player.vimeo.com/video/263856289?autoplay=1&dnt=1&muted=1')
    end

    it 'leaves a player alone when autoplay is off' do
      frame = iframe('https://www.bilibili.com/video/BV1GJ411x7h7?autoplay=0')
      expect([frame['src'], frame['allow'].include?('autoplay')])
        .to eq(['https://player.bilibili.com/player.html?bvid=BV1GJ411x7h7&autoplay=0', false])
    end

    it 'mutes a video' do
      video = render('/a.mp4?autoplay=1').at('video')
      expect([video.key?('autoplay'), video.key?('muted')]).to eq([true, true])
    end

    it 'drops autoplay from hidden audio, with a warning' do
      audio = nil
      expect(logged { audio = render('/a.mp3?hidden=1&autoplay=1').at('audio') }).to match(/autoplay/)
      expect(audio.key?('autoplay')).to be(false)
    end
  end

  describe 'default allow' do
    it 'allows fullscreen' do
      frame = iframe('https://vimeo.com/263856289')
      expect([frame['allow'], frame.key?('allowfullscreen')]).to eq(['encrypted-media; picture-in-picture; fullscreen', true])
    end
  end

  describe 'fallback link' do
    it 'follows a player with a link to the link as written' do
      doc = render('https://youtu.be/Ptk_1Dc2iPY', alt: 'A talk')
      link = doc.at('iframe + noscript a')
      expect([link['href'], link.text]).to eq(['https://youtu.be/Ptk_1Dc2iPY', 'A talk'])
    end

    it 'names the link after the title, or the provider' do
      expect(render('https://vimeo.com/263856289', title: 'T', alt: 'A').at('noscript a').text).to eq('T')
      expect(render('https://vimeo.com/263856289').at('noscript a').text).to eq('Vimeo video')
    end

    it 'puts a link in a script embed' do
      link = render('https://asciinema.org/a/335480', alt: 'Demo').at('div > noscript a')
      expect([link['href'], link.text]).to eq(['https://asciinema.org/a/335480', 'Demo'])
    end
  end

  describe 'marks' do
    it 'marks what it makes with the link as written' do
      doc = process_html(processor, '<p><img src="https://vimeo.com/263856289?id=x&class=y"></p>' \
                                    '<p><img src="/a.mp4"></p><p><img src="/a.mp3"></p>' \
                                    '<p><img src="https://asciinema.org/a/335480"></p>')
      expect(doc.css('[data-spaceship-media]').map { |n| [n.name, n['data-spaceship-media']] }).to eq([
        ['iframe', 'https://vimeo.com/263856289?id=x&class=y'], ['video', '/a.mp4'], ['audio', '/a.mp3'],
        ['div', 'https://asciinema.org/a/335480']
      ])
    end
  end

  describe 'facade' do
    subject(:processor) { configured('facade' => true) }

    let(:link) { 'https://www.youtube.com/watch?v=Ptk_1Dc2iPY' }

    it 'shows a button with the thumbnail instead of the player' do
      doc = render(link, alt: 'A talk')
      button = doc.at('button')
      image = button.at('img')
      expect([doc.at('iframe').ancestors('template').size, button['type'], image['src'], image['alt']])
        .to eq([1, 'button', 'https://i.ytimg.com/vi/Ptk_1Dc2iPY/hqdefault.jpg', 'A talk'])
      expect(button['aria-label']).to eq('Play: A talk')
      expect(button['data-spaceship-media']).to eq(link)
    end

    it 'keeps the player, starting on click, in a template' do
      frame = Nokogiri::HTML5.fragment(render(link).at('template').inner_html).at('iframe')
      expect(frame['src']).to eq('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY?autoplay=1')
      expect(frame['allow']).to include('autoplay')
    end

    it 'keeps the fallback link' do
      expect(render(link, alt: 'A talk').at('noscript a')['href']).to eq(link)
    end

    it 'adds its script once' do
      doc = process_html(processor, "<p><img src=\"#{link}\"></p><p><img src=\"#{link}\"></p>")
      scripts = doc.css('script[data-spaceship="media"]')
      expect([doc.css('button').size, scripts.size, scripts.first.text])
        .to eq([2, 1, Jekyll::Spaceship::MediaProcessor::FACADE_SCRIPT])
    end

    it 'documents the hash of its script' do
      digest = Base64.strict_encode64(Digest::SHA256.digest(Jekyll::Spaceship::MediaProcessor::FACADE_SCRIPT))
      readme = File.read(File.expand_path('../../../README.md', __dir__))
      expect(readme).to include("'sha256-#{digest}'")
    end

    it 'leaves other providers as players' do
      expect(render('https://vimeo.com/263856289').at('iframe')).not_to be_nil
    end
  end
end
