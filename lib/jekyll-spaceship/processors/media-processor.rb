# frozen_string_literal: true

require 'cgi'
require 'uri'
require 'addressable/uri'

module Jekyll::Spaceship
  class MediaProcessor < Processor
    # Below the table processor, which renders its cells again and would
    # turn an embed back into an image, and above the figure processor
    priority 15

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

    # Options of the element, never sent to a provider or with a file
    OPTIONS = %w(id class style width height frameborder allow autoplay loop
                 hidden poster file default-tab).freeze

    # Options a player understands too: sent along with an iframe's url
    PLAYER_OPTIONS = %w(autoplay loop).freeze

    # Permissions-policy features a media iframe may be allowed
    ALLOW_FEATURES = %w(autoplay encrypted-media picture-in-picture fullscreen
                        clipboard-write web-share accelerometer gyroscope).freeze

    # A file source: http(s), protocol-relative, absolute or relative,
    # never another scheme (javascript:, data:...)
    FILE_SOURCE = '\\A(?:(?i:https?):|(?![A-Za-z][A-Za-z0-9+.\\-]*:))(?:[^?#]*\\/)?'

    # Before an id: the scheme of a provider url, if any
    SCHEME = '\\A(?:https?:)?\\/\\/'

    # Ends an id: the end of the path segment
    ID_END = '(?=[\\/?#]|\\z)'

    PROVIDERS = [
      {
        name: 'Audio', media_type: 'audio',
        pattern: "#{FILE_SOURCE}(?<id>[^\\/?#]+\\.(?i:mp3|wav|ogg|mid|midi|aac|wma))(?=[?#]|\\z)"
      },
      {
        name: 'Video', media_type: 'video',
        pattern: "#{FILE_SOURCE}(?<id>[^\\/?#]+\\.(?i:avi|mp4|webm|ogg|ogv|flv|mkv|mov|wmv|3gp|rmvb|asf))(?=[?#]|\\z)"
      },
      {
        name: 'YouTube', kind: 'video', media_type: 'iframe',
        pattern: "(?i:#{SCHEME}(?:(?:www\\.|m\\.)?youtube(?:-nocookie)?\\.com\\/" \
                 '(?:watch\\?(?:[^#]*?&)?v=|embed\\/|v\\/)|youtu\\.be\\/))' \
                 '(?<id>[A-Za-z0-9_-]+)',
        base_url: ->(src, _match) {
          src.match?(/youtube-nocookie\.com\//i) ? 'https://www.youtube-nocookie.com/embed/' : 'https://www.youtube.com/embed/'
        }
      },
      {
        name: 'Vimeo', kind: 'video', media_type: 'iframe',
        pattern: "(?i:#{SCHEME}(?:www\\.)?vimeo\\.com\\/)(?<id>[0-9]+)(?:\\/(?<h>[0-9a-f]+))?#{ID_END}",
        base_url: 'https://player.vimeo.com/video/',
        # an unlisted video's hash
        path_params: %w(h)
      },
      {
        name: 'Dailymotion', kind: 'video', media_type: 'iframe',
        pattern: "(?i:#{SCHEME}(?:(?:www\\.)?dailymotion\\.com\\/video\\/|dai\\.ly\\/))(?<id>[A-Za-z0-9_-]+)",
        base_url: 'https://www.dailymotion.com/embed/video/'
      },
      {
        name: 'Spotify', kind: 'player', media_type: 'iframe',
        pattern: "(?i:#{SCHEME}open\\.spotify\\.com\\/track\\/)(?<id>[A-Za-z0-9]+)#{ID_END}",
        base_url: 'https://open.spotify.com/embed/track/',
        height: 80
      },
      {
        name: 'Spotify', kind: 'player', media_type: 'iframe',
        pattern: "(?i:#{SCHEME}open\\.spotify\\.com\\/episode\\/)(?<id>[A-Za-z0-9]+)#{ID_END}",
        base_url: 'https://open.spotify.com/embed/episode/',
        height: 152
      },
      {
        # the widget takes the track's url, so nothing is fetched
        name: 'SoundCloud', kind: 'player', media_type: 'iframe',
        pattern: "(?i:#{SCHEME}(?:www\\.|m\\.)?soundcloud\\.com\\/)(?<id>[^\\/?#\\s]+\\/(?:sets\\/)?[^\\/?#\\s]+)#{ID_END}",
        base_url: 'https://w.soundcloud.com/player/',
        id_param: 'url',
        id_value: ->(id) { "https://soundcloud.com/#{id}" },
        height: 125
      },
      {
        name: 'GitHub Gist', media_type: 'script',
        pattern: "(?i:#{SCHEME}gist\\.github\\.com\\/)(?<user>[A-Za-z0-9-]+)\\/(?<id>[0-9a-f]{20,})#{ID_END}",
        base_url: ->(_src, match) { "https://gist.github.com/#{match[:user]}/" },
        url_suffix: '.js',
        script_params: %w(file)
      },
      {
        name: 'CodePen', kind: 'player', media_type: 'iframe',
        pattern: "(?i:#{SCHEME}codepen\\.io\\/)(?<user>[A-Za-z0-9_-]+)\\/(?i:pen|embed)\\/(?<id>[A-Za-z0-9]+)#{ID_END}",
        base_url: ->(_src, match) { "https://codepen.io/#{match[:user]}/embed/" },
        params: { 'default-tab' => 'result' },
        options: %w(default-tab)
      },
      {
        name: 'CodeSandbox', kind: 'player', media_type: 'iframe',
        pattern: "(?i:#{SCHEME}codesandbox\\.io\\/(?:s|p\\/sandbox|embed)\\/)(?<id>[A-Za-z0-9_-]+)#{ID_END}",
        base_url: 'https://codesandbox.io/embed/'
      },
      {
        name: 'Loom', kind: 'video', media_type: 'iframe',
        pattern: "(?i:#{SCHEME}(?:www\\.)?loom\\.com\\/(?:share|embed)\\/)(?<id>[A-Za-z0-9]+)#{ID_END}",
        base_url: 'https://www.loom.com/embed/'
      },
      {
        name: 'Bilibili', kind: 'video', media_type: 'iframe',
        pattern: "(?i:#{SCHEME}(?:www\\.|m\\.)?bilibili\\.com\\/video\\/)(?<id>BV[A-Za-z0-9]+)#{ID_END}",
        base_url: 'https://player.bilibili.com/player.html',
        id_param: 'bvid'
      },
      {
        name: 'asciinema', media_type: 'script',
        pattern: "(?i:#{SCHEME}asciinema\\.org\\/a\\/)(?<id>[A-Za-z0-9]+)#{ID_END}",
        base_url: 'https://asciinema.org/a/',
        url_suffix: '.js',
        script_id: 'asciicast-{id}',
        async: true
      }
    ].map { |provider| provider.merge(pattern: Regexp.new(provider[:pattern])).freeze }.freeze

    def html_may_apply?(html)
      html.match?(/<img/i)
    end

    def on_handle_html_document(doc)
      # repeats of a media get their own id, per page
      @used_ids = Hash.new(0)
      doc.css('img').each do |element|
        PROVIDERS.each do |provider|
          break if handle_media(element, provider)
        end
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

    # Replaces element with the media of provider when its src is one;
    # whether it was
    def handle_media(element, data)
      src = element['src'].to_s
      match = data[:pattern].match(src)
      return false if match.nil?

      id = match[:id]
      return false if id.nil? || id.empty?

      media_type = data[:media_type]
      qs = query_params(src).reject { |_k, v| v == id || v == '' }
      cfg = media_config(qs, id)
      cfg['src'] = media_url(src, match, data, qs)
      return false if cfg['src'].nil?

      case media_type
      when 'audio'
        cfg['autoplay'] = qs['autoplay']
        cfg['loop'] = qs['loop']
        cfg['style'] += ';display: none;' if qs['hidden']
        handle_audio(element, { cfg: cfg })
      when 'video'
        cfg['autoplay'] = qs['autoplay']
        cfg['loop'] = qs['loop']
        cfg['poster'] = qs['poster']
        video_size(cfg, qs)
        handle_video(element, { cfg: cfg })
      when 'iframe'
        cfg['title'] = iframe_title(element, data)
        cfg['width'] = qs['width'] || data[:width] || cfg['width']
        cfg['height'] = qs['height'] || data[:height] || cfg['height']
        border = (qs['frameborder'] || cfg['frameborder']).to_s
        cfg['style'] = "#{cfg['style']};border: 0" if border.empty? || border == '0'
        cfg['allow'] = qs['allow'] ? allowed_features(qs['allow'], cfg['allow']) : cfg['allow']
        handle_iframe(element, { cfg: cfg })
      when 'script'
        cfg['script_id'] = data[:script_id]&.gsub('{id}', id)
        cfg['async'] = data[:async]
        handle_script(element, { cfg: cfg })
      end
      self.handled = true
    end

    # The query of a link as a hash. Everything after the first "?" is the
    # query; further "?" separate parameters too, e.g. "watch?v=ID?width=800"
    # (README style). A malformed escape is kept as written.
    def query_params(src)
      query = src.split('#', 2).first.to_s[/\?(.*)\z/m, 1].to_s.tr('?', '&')
      query.split('&').each_with_object({}) do |pair, params|
        next if pair.empty?

        key, value = pair.split('=', 2)
        params[decode(key)] = decode(value.to_s)
      end
    end

    def decode(value)
      URI.decode_www_form_component(value)
    rescue ArgumentError
      value
    end

    def media_config(qs, id)
      cfg = config['default'].dup
      cfg['class'] = (qs['class'] || cfg['class']).to_s.gsub('{id}', id)
      cfg['style'] = (qs['style'] || cfg['style']).to_s
      cfg['id'] = qs['id'] ? qs['id'].gsub('{id}', id) : unique_id(cfg['id'].to_s.gsub('{id}', id.gsub(/[\s\/]+/, '-')))
      cfg
    end

    # The id, suffixed when the page already has it: media-ID, media-ID-2...
    def unique_id(id)
      @used_ids ||= Hash.new(0)
      count = (@used_ids[id] += 1)
      count > 1 ? "#{id}-#{count}" : id
    end

    # The url of the player, script or file; nil when it can't be made
    def media_url(src, match, data, qs)
      params = forwarded_params(qs, data)
      if %w(audio video).include?(data[:media_type])
        return file_url(src, params)
      end

      params = (data[:params] || {}).merge(params)
      data[:path_params].to_a.each { |name| params[name] = match[name] if match[name] }
      id = match[:id]
      if data[:id_param]
        value = data[:id_value] ? data[:id_value].call(id) : id
        params = { data[:id_param] => value }.merge(params)
      end
      base_url = data[:base_url]
      base_url = base_url.call(match.string, match) if base_url.respond_to?(:call)
      url = "#{base_url}#{data[:id_param] ? '' : id}#{data[:url_suffix]}"
      params.empty? ? url : "#{url}?#{URI.encode_www_form(params)}"
    end

    # The parameters sent with the url: none of the options
    def forwarded_params(qs, data)
      return qs.slice(*data[:script_params].to_a) if data[:media_type] == 'script'

      keep = data[:options].to_a
      keep += PLAYER_OPTIONS if data[:media_type] == 'iframe'
      qs.reject { |key, _| OPTIONS.include?(key) && !keep.include?(key) }
    end

    # A file's url, escaped as Jekyll escapes urls, with its query
    def file_url(src, params)
      path, fragment = src.split('#', 2)
      path = path.split('?', 2).first
      uri = Addressable::URI.parse(fragment ? "#{path}##{fragment}" : path).normalize
      uri.query = URI.encode_www_form(params) unless params.empty?
      uri.to_s
    rescue Addressable::URI::InvalidURIError => e
      warn_once("#{src} is not a valid url (#{e.class.name.split('::').last}), left as an image")
      nil
    end

    # Width and height of a video, if given: pixels as attributes, others
    # as style. The iframe defaults don't apply.
    def video_size(cfg, qs)
      %w(width height).each do |name|
        cfg.delete(name)
        value = qs[name].to_s.strip
        next if value.empty?

        if value.match?(/\A\d+\z/)
          cfg[name] = value
        else
          cfg['style'] = "#{cfg['style']};#{name}: #{value}"
        end
      end
    end

    # The accessible name of an iframe: its title, alt text or provider
    def iframe_title(element, data)
      [element['title'], element['alt']].map { |v| v.to_s.strip }.find { |v| !v.empty? } ||
        "#{data[:name]} #{data[:kind] || 'player'}"
    end

    # Features of an `allow` option that a media iframe may have
    def allowed_features(value, default)
      features = value.split(/[;,]/).map { |v| v.strip.split.first.to_s }.reject(&:empty?)
      known, unknown = features.partition { |f| ALLOW_FEATURES.include?(f.downcase) }
      unknown.each { |f| warn_once("unknown allow feature `#{f}` dropped") }
      known.empty? ? default : known.map(&:downcase).uniq.join('; ')
    end

    def warn_once(message)
      @warned ||= {}
      return if @warned[message]

      @warned[message] = true
      logger.warn message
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
        "#{cfg['width'] ? " width=\"#{h cfg['width']}\"" : ''}"\
        "#{cfg['height'] ? " height=\"#{h cfg['height']}\"" : ''}"\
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
      return if element.parent.nil?

      place_block(element, Html.fragment_for(element, html).children.first)
    end

    # Put a block in the place of element. A block can't sit in a <p>:
    # the paragraph is split around it, and halves left empty go.
    def place_block(element, block)
      paragraph = element.parent
      return element.replace(block) unless paragraph.name == 'p'

      rest = paragraph.document.create_element('p')
      rest.children = element.xpath('following-sibling::node()')
      element.unlink
      paragraph.add_next_sibling(block)
      block.add_next_sibling(rest)
      [paragraph, rest].each { |p| p.unlink if blank?(p) }
    end

    def blank?(node)
      node.children.all? { |n| n.text? && n.content.strip.empty? }
    end

    def h(value)
      CGI.escapeHTML(value.to_s)
    end
  end
end
