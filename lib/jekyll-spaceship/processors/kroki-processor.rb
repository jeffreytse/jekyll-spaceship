# frozen_string_literal: true

require "net/http"
require "base64"
require "zlib"

module Jekyll::Spaceship
  # Renders fenced code blocks of the diagram languages Kroki supports
  # (Graphviz, D2, BPMN, Vega-Lite...) with a Kroki server. Opt-in: add
  # `kroki-processor` to the processors of _config.yml.
  class KrokiProcessor < Processor
    exclude :none

    # Languages whose Kroki diagram type has another name
    ALIASES = { 'dot' => 'graphviz' }.freeze

    def self.config
      {
        # 'default': an image of the kroki url; 'pre-fetch': the svg inlined
        'mode' => 'default',
        'src' => 'https://kroki.io',
        # PlantUML and Mermaid have their own processors
        'languages' => %w[
          graphviz dot d2 bpmn bytefield ditaa erd excalidraw nomnoml
          pikchr structurizr svgbob symbolator tikz vega vegalite wavedrom
          wireviz blockdiag seqdiag actdiag nwdiag packetdiag rackdiag umlet
          dbml
        ],
        'css' => {
          'class' => 'kroki'
        }
      }
    end

    def markdown_may_apply?(content)
      content.match?(pattern)
    end

    def on_handle_markdown(content)
      content.gsub(pattern) do
        block = Regexp.last_match(0)
        lang = Regexp.last_match(:lang)
        code = dedent(Regexp.last_match(:code))
        html = handle_kroki(diagram_type(lang), code)
        if html.nil?
          block
        else
          self.handled = true
          html
        end
      end
    end

    # Feed readers drop inline svg: a link to the entry instead
    def on_handle_feed(body, url)
      Feed::Fallback.diagrams(body, url, config['css']['class'])
    end

    # An img tag or inline svg for the diagram, or nil to leave its block
    def handle_kroki(type, code)
      url = get_url(type, code)
      data = { 'type' => 'url', 'body' => url }
      if self.config['mode'] == 'pre-fetch'
        # failures are warned about; the code block stays readable
        data = self.class.fetch_img_data(url, self.config['timeout'])
        return if data.nil?
      end
      # the fetched data is cached: change a copy
      # D2 and others write labels as html in the svg
      data = data.merge(
        'class' => self.config['css']['class'],
        'alt' => "#{type} diagram",
        'foreign_object' => true
      )
      if data['type'].include?('svg')
        # Graphviz and others send a doctype, out of place inside a page
        data['body'] = data['body'].sub(/<!DOCTYPE[^>]*>/i, '')
      end
      self.class.make_img_tag(data).strip
    end

    # GET {src}/{type}/svg/{source deflated (zlib), then url-safe base64}
    def get_url(type, code)
      src = self.config['src'].to_s.chomp('/')
      payload = Zlib::Deflate.deflate(code.encode('UTF-8'), Zlib::BEST_COMPRESSION)
      "#{src}/#{type}/svg/#{Base64.urlsafe_encode64(payload)}"
    end

    def diagram_type(lang)
      ALIASES.fetch(lang, lang)
    end

    private

    # A fenced block of a configured language: the closing fence is the
    # opening one or longer, and the language is the whole info string
    def pattern
      langs = Array(self.config['languages']).map { |l| Regexp.escape(l.to_s) }
      return /(?!)/ if langs.empty?

      /^[ \t]*(?<fence>`{3,}|~{3,})[ \t]*(?<lang>#{langs.join('|')})[ \t]*\n
        (?<code>.*?)
        ^[ \t]*\k<fence>[`~]*[ \t]*$/mx
    end

    # The diagram without surrounding blank lines and the indentation all
    # its lines share (e.g. a block in a list item)
    def dedent(code)
      code = code.sub(/\A(?:[ \t]*\n)+/, '').rstrip
      indent = code.scan(/^[ \t]*(?=\S)/).map(&:size).min || 0
      code.gsub(/^[ \t]{0,#{indent}}/, '')
    end
  end
end
