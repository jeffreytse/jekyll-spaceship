# frozen_string_literal: true

require 'cgi'
require 'uri'
require 'net/http'

module Jekyll::Spaceship
  class MediaProcessor < Processor
    def self.config
      {
        'default' => {
          'id' => 'media-{id}',
          'class' => 'media',
          'width' => '100%',
          'height' => 350,
          'frameborder' => 0,
          'style' => 'max-width: 600px;outline: none',
          'allow' => 'encrypted-media; picture-in-picture'
        }
      }
    end

    def html_may_apply?(html)
      html.match?(/<img/i)
    end

    def on_handle_html_document(doc)
      # handle each img tag
      doc.css('img').each do |element|
        handle_normal_audio(element)
        handle_normal_video(element)
        handle_youtube(element)
        handle_vimeo(element)
        handle_dailymotion(element)
        handle_spotify(element)
        handle_spotify_podcast(element)
        handle_soundcloud(element)
        handle_gist(element)
        handle_codepen(element)
        handle_codesandbox(element)
        handle_loom(element)
        handle_bilibili(element)
        handle_asciinema(element)
      end
    end

    # Feed readers drop players (iframes) and run no script: a link to the
    # player, or to the entry for a script embed. Audio and video stay.
    def on_handle_feed(body, url)
      body.css('iframe[src]').each do |frame|
        next unless media?(frame)

        title = frame['title'].to_s.strip
        Feed::Fallback.link(frame, frame['src'], title.empty? ? frame['src'] : title)
      end
      body.css('div').each do |node|
        Feed::Fallback.link(node, url, 'View the embed') if media?(node) && node.at_css('> script')
      end
    end

    # Made by this processor: its id or class
    def media?(node)
      defaults = config['default']
      id = defaults['id'].to_s.split('{id}').first.to_s
      (!id.empty? && node['id'].to_s.start_with?(id)) || node.classes.include?(defaults['class'].to_s)
    end

    # Examples:
    # ![audio](//www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3)
    # ![audio](//www.expample.com/examples/t-rex-roar.mp3?autoplay=true&loop=true)
    def handle_normal_audio(element)
      handle_media(element, {
        media_type: 'audio',
        host: '\\A(https?:\\/\\/)?[^?#]*\\/',
        id: '([^/?#]+\\.(mp3|wav|ogg|mid|midi|aac|wma))(?=[?#]|\\z)'
      })
    end


    # Examples:
    # ![video](//www.html5rocks.com/en/tutorials/video/basics/devstories.webm)
    # ![video](//techslides.com/demos/sample-videos/small.ogv?allow=autoplay)
    # ![video](//techslides.com/demos/sample-videos/small.mp4?width=400)
    # ![video](/assets/clip.mp4?poster=/assets/clip.jpg)
    def handle_normal_video(element)
      handle_media(element, {
        media_type: 'video',
        host: '\\A(https?:\\/\\/)?[^?#]*\\/',
        id: '([^/?#]+\\.(avi|mp4|webm|ogg|ogv|flv|mkv|mov|wmv|3gp|rmvb|asf))(?=[?#]|\\z)'
      })
    end

    # Examples:
    # ![youtube](https://www.youtube.com/watch?v=XA2WjJbmmoM "title")
    # ![youtube](http://www.youtube.com/embed/w-m_yZCLF5Q)
    # ![youtube](//youtu.be/mEP3YXaSww8?height=100%&width=400)
    # ![youtube](https://www.youtube-nocookie.com/embed/w-m_yZCLF5Q)
    def handle_youtube(element)
      # privacy-enhanced links keep their domain
      nocookie = element.get_attribute('src').to_s.include?('youtube-nocookie.com/')
      handle_media(element, {
        media_type: 'iframe',
        host: '(https?:)?\\/\\/.*youtu.*',
        id: '(?<=\\?v\\=|embed\\/|\\.be\\/)([a-zA-Z0-9\\_\\-]+)',
        base_url: nocookie ? 'https://www.youtube-nocookie.com/embed/' : 'https://www.youtube.com/embed/'
      })
    end

    # Examples:
    # ![vimeo](https://vimeo.com/263856289)
    # ![vimeo](https://vimeo.com/263856289?height=100%&width=400)
    def handle_vimeo(element)
      handle_media(element, {
        media_type: 'iframe',
        host: '(https?:)?\\/\\/vimeo\\.com\\/',
        id: '([0-9]+)',
        base_url: "https://player.vimeo.com/video/"
      })
    end

    # Examples:
    # ![dailymotion](https://www.dailymotion.com/video/x7tgcev)
    # ![dailymotion](https://dai.ly/x7tgcev?height=100%&width=400)
    def handle_dailymotion(element)
      handle_media(element, {
        media_type: 'iframe',
        host: '(https?:)?\\/\\/(?>www\\.)?dai\\.?ly(?>motion\\.com\\/video)?\\/',
        id: '([a-zA-Z0-9\\_\\-]+)',
        base_url: "https://www.dailymotion.com/embed/video/"
      })
    end

    # Examples:
    # ![spotify](//open.spotify.com/track/4Dg5moVCTqxAb7Wr8Dq2T5)
    # ![spotify](//open.spotify.com/track/37mEkAaqCE7FXMvnlVA8pp?width=400)
    def handle_spotify(element)
      handle_media(element, {
        media_type: 'iframe',
        host: '(https?:)?\\/\\/open\\.spotify\\.com\\/track\\/',
        id: '(?<=track\\/)([a-zA-Z0-9\\_\\-]+)',
        base_url: "https://open.spotify.com/embed/track/",
        height: 80
      })
    end

    # Examples:
    # ![spotify podcast](//open.spotify.com/episode/31AxcwYdjsFtStds5JVWbT)
    # ![spotify podcast](//open.spotify.com/episode/44gfWHnwbmSY7Euw6Nb39k?width=400)
    def handle_spotify_podcast(element)
      handle_media(element, {
        media_type: 'iframe',
        host: '(https?:)?\\/\\/open\\.spotify\\.com\\/episode\\/',
        id: '(?<=episode\\/)([a-zA-Z0-9\\_\\-]+)',
        base_url: "https://open.spotify.com/embed/episode/",
        height: 152
      })
    end

    # Examples:
    # ![soundcloud](//soundcloud.com/aviciiofficial/preview-avicii-vs-lenny)
    def handle_soundcloud(element)
      handle_media(element, {
        media_type: 'iframe',
        id_from: 'html',
        host: '(https?:)?\\/\\/soundcloud\\.com\\/.+\\/[^\\?]+',
        id: '(?<=soundcloud:\\/\\/sounds:)([0-9]+)',
        base_url: "https://w.soundcloud.com/player/?url="\
          "https%3A//api.soundcloud.com/tracks/",
        height: 125,
      })
    end

    # Examples:
    # ![gist](https://gist.github.com/octocat/6cad326836d38bd3a7ae)
    # ![gist](https://gist.github.com/octocat/6cad326836d38bd3a7ae?file=hello_world.rb)
    def handle_gist(element)
      user = element.get_attribute('src').to_s[%r{gist\.github\.com/([A-Za-z0-9-]+)/}, 1]
      handle_media(element, {
        media_type: 'script',
        host: '(https?:)?\\/\\/gist\\.github\\.com\\/[A-Za-z0-9-]+\\/',
        id: '([0-9a-f]{20,})(?=[\\/?#]|\\z)',
        base_url: "https://gist.github.com/#{user}/",
        url_suffix: '.js',
        script_params: %w(file)
      })
    end

    # Examples:
    # ![codepen](https://codepen.io/chriscoyier/pen/gfdDu)
    # ![codepen](https://codepen.io/chriscoyier/pen/gfdDu?default-tab=html,result)
    def handle_codepen(element)
      user = element.get_attribute('src').to_s[%r{codepen\.io/([A-Za-z0-9_-]+)/(?:pen|embed)/}, 1]
      handle_media(element, {
        media_type: 'iframe',
        host: '(https?:)?\\/\\/codepen\\.io\\/[A-Za-z0-9_-]+\\/(?:pen|embed)\\/',
        id: '([A-Za-z0-9]+)(?=[\\/?#]|\\z)',
        base_url: "https://codepen.io/#{user}/embed/",
        params: { 'default-tab' => 'result' }
      })
    end

    # Examples:
    # ![codesandbox](https://codesandbox.io/s/new)
    # ![codesandbox](https://codesandbox.io/p/sandbox/react-new?width=500)
    def handle_codesandbox(element)
      handle_media(element, {
        media_type: 'iframe',
        host: '(https?:)?\\/\\/codesandbox\\.io\\/(?:s|p\\/sandbox|embed)\\/',
        id: '([A-Za-z0-9_-]+)(?=[\\/?#]|\\z)',
        base_url: 'https://codesandbox.io/embed/'
      })
    end

    # Examples:
    # ![loom](https://www.loom.com/share/0281766fa2d04bb788eaf19e65135184)
    def handle_loom(element)
      handle_media(element, {
        media_type: 'iframe',
        host: '(https?:)?\\/\\/(?:www\\.)?loom\\.com\\/(?:share|embed)\\/',
        id: '([A-Za-z0-9]+)(?=[\\/?#]|\\z)',
        base_url: 'https://www.loom.com/embed/'
      })
    end

    # Examples:
    # ![bilibili](https://www.bilibili.com/video/BV1GJ411x7h7)
    # ![bilibili](https://www.bilibili.com/video/BV1GJ411x7h7?autoplay=0)
    def handle_bilibili(element)
      handle_media(element, {
        media_type: 'iframe',
        host: '(https?:)?\\/\\/(?:www\\.|m\\.)?bilibili\\.com\\/video\\/',
        id: '(BV[A-Za-z0-9]+)(?=[\\/?#]|\\z)',
        base_url: 'https://player.bilibili.com/player.html',
        id_param: 'bvid'
      })
    end

    # Examples:
    # ![asciinema](https://asciinema.org/a/335480)
    def handle_asciinema(element)
      handle_media(element, {
        media_type: 'script',
        host: '(https?:)?\\/\\/asciinema\\.org\\/a\\/',
        id: '([A-Za-z0-9]+)(?=[\\/?#]|\\z)',
        base_url: 'https://asciinema.org/a/',
        url_suffix: '.js',
        script_id: 'asciicast-{id}',
        async: true
      })
    end

    def media_pattern(host, id)
      @media_patterns ||= {}
      @media_patterns[[host, id]] ||= /#{host}#{id}\S*/
    end

    def handle_media(element, data)
      host = data[:host]
      src = element.get_attribute('src')
      title = element.get_attribute('title')
      id = data[:id_from] === 'html' ? '()' : data[:id]
      match_data = src&.match(media_pattern(host, id))
      return if match_data.nil?

      media_type = data[:media_type]
      base_url = data[:base_url]
      id = data[:id_from] === 'html' \
        ? get_id_from_html(src, data[:id]) \
        : match_data[2]
      # leave the image alone when no media id could be found
      return if id.nil? || id.empty?
      # everything after the first "?" is the query; further "?" separate
      # parameters too, e.g. "watch?v=ID?width=800" (README style)
      qs = src.match(/(?<=\?)(\S*?)$/).to_s.tr('?', '&')
      qs = Hash[URI.decode_www_form(qs)].reject do |k, v|
        next true if v == id or v == ''
      end

      # the poster is an attribute of the video, not part of its url
      poster = qs.delete('poster') if media_type == 'video'

      cfg = self.config['default'].dup
      cfg['id'] = qs['id'] || cfg['id']
      cfg['class'] = qs['class'] || cfg['class']
      cfg['style'] = qs['style'] || cfg['style']
      cfg['id'] = cfg['id'].gsub('{id}', id)
      cfg['class'] = cfg['class'].gsub('{id}', id)

      # scripts only take the parameters they understand; the others
      # (id, class, style...) belong to the wrapper
      params = media_type == 'script' ? qs.slice(*data[:script_params].to_a) : qs
      params = (data[:params] || {}).merge(params)
      params = { data[:id_param] => id }.merge(params) if data[:id_param]
      url = base_url \
        ? "#{base_url}#{data[:id_param] ? '' : id}#{data[:url_suffix]}" \
        : src
      cfg['src'] = URI(url).tap do |v|
        v.query = params.empty? ? nil : URI.encode_www_form(params) if params.size > 0 || poster
      end

      case media_type
      when 'audio'
        cfg['autoplay'] = qs['autoplay'] || data[:autoplay] || cfg['autoplay']
        cfg['loop'] = qs['loop'] || data[:loop] || cfg['loop']
        cfg['style'] += ';display: none;' if qs['hidden']
        handle_audio(element, { cfg: cfg })
      when 'video'
        cfg['autoplay'] = qs['autoplay'] || data[:autoplay] || cfg['autoplay']
        cfg['loop'] = qs['loop'] || data[:loop] || cfg['loop']
        cfg['poster'] = poster
        handle_video(element, { cfg: cfg })
      when 'iframe'
        cfg['title'] = title
        cfg['width'] = qs['width'] || data[:width] || cfg['width']
        cfg['height'] = qs['height'] || data[:height] || cfg['height']
        cfg['frameborder'] = qs['frameborder'] || cfg['frameborder']
        cfg['allow'] = qs['allow'] || cfg['allow']
        handle_iframe(element, { cfg: cfg })
      when 'script'
        cfg['script_id'] = data[:script_id]&.gsub('{id}', id)
        cfg['async'] = data[:async]
        handle_script(element, { cfg: cfg })
      end
      self.handled = true
    end

    def handle_audio(element, data)
      cfg = data[:cfg]
      html = "<audio"\
        " id=\"#{h cfg['id']}\""\
        " class=\"#{h cfg['class']}\""\
        " #{cfg['autoplay'] ? 'autoplay' : ''}"\
        " #{cfg['loop'] ? 'loop' : ''}"\
        " src=\"#{h cfg['src']}\""\
        " style=\"#{h cfg['style']}\""\
        " controls>" \
        " Your browser doesn't support HTML5 audio."\
        " Here is a <a href=\"#{h cfg['src']}\">link to download the audio</a>"\
        " instead."\
        "</audio>"
      return if element.parent.nil?
      element.replace(Html.fragment_for(element, html).children.first)
    end

    def handle_video(element, data)
      cfg = data[:cfg]
      html = "<video"\
        " id=\"#{h cfg['id']}\""\
        " class=\"#{h cfg['class']}\""\
        " style=\"#{h cfg['style']}\""\
        " #{cfg['autoplay'] ? 'autoplay' : ''}"\
        " #{cfg['loop'] ? 'loop' : ''}"\
        "#{cfg['poster'] ? " poster=\"#{h cfg['poster']}\"" : ''}"\
        " controls>" \
        " <source src=\"#{h cfg['src']}\">" \
        " Your browser doesn't support HTML5 video."\
        " Here is a <a href=\"#{h cfg['src']}\">link to download the video</a>"\
        " instead."\
        "</video>"
      return if element.parent.nil?
      element.replace(Html.fragment_for(element, html).children.first)
    end

    def handle_iframe(element, data)
      cfg = data[:cfg]
      html = "<iframe"\
        " id=\"#{h cfg['id']}\""\
        " class=\"#{h cfg['class']}\""\
        " src=\"#{h cfg['src']}\""\
        " title=\"#{h cfg['title']}\""\
        " width=\"#{h cfg['width']}\""\
        " height=\"#{h cfg['height']}\""\
        " style=\"#{h cfg['style']}\""\
        " allow=\"#{h cfg['allow']}\""\
        " frameborder=\"#{h cfg['frameborder']}\""\
        " allowfullscreen>"\
        "</iframe>"
      return if element.parent.nil?
      element.replace(Html.fragment_for(element, html).children.first)
    end

    # Script embeds (e.g. GitHub Gist, asciinema) write their content next
    # to the script, so the wrapper carries the media id, class and style.
    def handle_script(element, data)
      cfg = data[:cfg]
      html = "<div"\
        " id=\"#{h cfg['id']}\""\
        " class=\"#{h cfg['class']}\""\
        " style=\"#{h cfg['style']}\">"\
        "<script src=\"#{h cfg['src']}\""\
        "#{cfg['script_id'] ? " id=\"#{h cfg['script_id']}\"" : ''}"\
        "#{cfg['async'] ? ' async' : ''}>"\
        "</script>"\
        "</div>"
      parent = element.parent
      return if parent.nil?

      # a <div> can't sit in a <p>: replace a paragraph holding only the link
      alone = parent.name == 'p' && parent.children.all? { |n| n.equal?(element) || n.text.strip.empty? }
      target = alone ? parent : element
      target.replace(Html.fragment_for(target, html).children.first)
    end

    def h(value)
      CGI.escapeHTML(value.to_s)
    end

    def get_id_from_html(url, pattern)
      id = ''
      begin
        url = 'https:' + url if url.start_with? '//'
        res = Net::HTTP.get_response URI(url)
        raise res.body unless res.is_a?(Net::HTTPSuccess)
        res.body.match pattern do |match_data|
          id = match_data[0]
          break
        end
      rescue StandardError => msg
        data = url
        logger.warn msg
      end
      id
    end
  end
end
