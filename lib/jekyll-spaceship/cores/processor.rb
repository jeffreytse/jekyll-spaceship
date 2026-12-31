# frozen_string_literal: true

require 'base64'
require 'cgi'
require 'net/http'
require 'nokogiri'
require 'openssl'

module Jekyll::Spaceship
  # Raised when a processor fails, naming the processor and the page; the
  # original error is its cause.
  class ProcessorError < StandardError; end

  class Processor
    DEFAULT_PRIORITY = 20

    PRIORITY_MAP = {
      :lowest  => 0,
      :low     => 10,
      :normal  => 20,
      :high    => 30,
      :highest => 40,
    }.freeze

    attr_reader :page
    attr_reader :logger
    attr_reader :config
    attr_reader :priority
    attr_reader :registers
    attr_reader :exclusions
    attr_accessor :handled

    def name
      self.class.class_name
    end

    def self.class_name
      self.name.split('::').last
    end

    def filename
      self.name
        .gsub(/([A-Z]+)([A-Z][a-z])/,'\1-\2')
        .gsub(/([a-z\d])([A-Z])/,'\1-\2')
        .tr("_", "-")
        .downcase
    end

    def initialize()
      self.initialize_priority
      self.initialize_register
      self.initialize_exclusions
      @logger = Logger.new(self.name)
      @config = self.class.prepare_config(Config.store(self.filename, self.class.config))
      @handled_files = {}
    end

    DEFAULT_REGISTERS = [
      [:pages, [:pre_render, :post_render]],
      [:documents, [:pre_render, :post_render]]
    ].freeze

    DEFAULT_EXCLUSIONS = [:code, :math, :liquid_filter].freeze

    def initialize_priority
      value = self.class.declared(:priority)
      @priority = value.is_a?(Numeric) ? value : PRIORITY_MAP[value]
      @priority = DEFAULT_PRIORITY if @priority.nil?
    end

    def initialize_register
      registers = self.class.declared(:registers)
      registers = DEFAULT_REGISTERS if registers.nil? || registers.empty?
      @registers = registers.map { |container, events| [container, events.dup] }
    end

    def initialize_exclusions
      exclusions = self.class.declared(:exclusions)
      exclusions = DEFAULT_EXCLUSIONS if exclusions.nil? || exclusions.empty?
      @exclusions = exclusions.uniq
    end

    # Class level declarations are stored per processor class, so they do
    # not depend on the order in which processors are loaded.
    def self.declared(name)
      (@_declarations ||= {})[name]
    end

    def self.declare(name, value)
      (@_declarations ||= {})[name] = value
    end

    def self.priority(value)
      declare :priority, (value.is_a?(Numeric) ? value : value.to_sym)
    end

    def self.register(container, *events)
      declare :registers, (declared(:registers) || []) + [[container, events]]
    end

    def self.exclude(*types)
      declare :exclusions, types
    end

    def self.config
    end

    # The processor's config as used while building: a frozen copy, so no
    # page can change it for the next, normalized by normalize_config.
    def self.prepare_config(config)
      return config if config.nil?

      deep_freeze(normalize_config(Marshal.load(Marshal.dump(config))))
    end

    # Override to turn accepted shorthands into one canonical form once,
    # when the config is loaded, instead of on every page.
    def self.normalize_config(config)
      config
    end

    def self.deep_freeze(value)
      case value
      when Hash then value.each_value { |v| deep_freeze(v) }
      when Array then value.each { |v| deep_freeze(v) }
      end
      value.freeze
    end

    def next?
      true
    end

    def process?
      (Type.html?(output_ext) or Type.markdown?(ext)) && Manager.page_uses?(@page, self)
    end

    def ext
      Manager.ext @page
    end

    def output_ext
      Manager.output_ext @page
    end

    def converter(name)
      Manager.converter @page, name
    end

    def dispatch(page, container, event)
      @page = page
      @handled = false
      return unless self.process?

      method = "on_#{container}_#{event}"
      self.send method, @page if self.respond_to? method
      method = ''
      if event.to_s.start_with?('pre')
        if Type.markdown? ext
          method = 'on_handle_markdown'
        end
        if self.respond_to?(method) && self.markdown_may_apply?(@page.content)
          @page.content = self.pre_exclude @page.content
          @page.content = self.send method, @page.content
          @page.content = self.post_exclude @page.content
        end
      elsif Type.html? output_ext
        dispatch_html
      elsif Type.css? output_ext
        if self.respond_to? 'on_handle_css'
          @page.output = self.on_handle_css @page.output
        end
      end
    end

    # Processors implementing on_handle_html_document work on the page
    # document shared through Manager; legacy string handlers get the
    # serialized output.
    # Cheap checks a processor can override to skip a page. They may be
    # true for pages the processor ends up leaving alone, never false for
    # a page it would change.
    def markdown_may_apply?(_content)
      true
    end

    def html_may_apply?(_html)
      true
    end

    # Characters of the source can be written as entities, which hide them
    # from a check on the raw html
    def self.entity_encoded?(html)
      html.include?('&#') || html.match?(/&(colon|lowbar|UnderBar|plus|dollar|bsol|lpar|lsqb);/)
    end

    def dispatch_html
      if self.respond_to? :on_handle_html_document
        # Parsing is the costly part: skip pages with nothing to handle.
        # The output is only checked while no processor changed the page.
        return if !Manager.document_dirty?(@page) && !self.html_may_apply?(@page.output)

        self.on_handle_html_document Manager.document(@page)
        Manager.touch_document(@page) if self.handled
      elsif self.method(:on_handle_html).owner != Processor
        Manager.flush_document(@page)
        @page.output = self.on_handle_html @page.output
      end
    end

    # The HTML stage on the content of a page, without its layout, parsed
    # as a page of its own: for a feed entry (Feed::Content). html: the
    # content as text, for the cheap check, or nil once another processor
    # changed it. Whether the processor changed the document.
    #
    # Override `on_handle_feed(body, url)` to make what the processor put
    # in the content readable in a feed reader, which runs no script and
    # drops styles: e.g. an interactive map becomes a link to url, the
    # entry's absolute URL (Feed::Fallback.link).
    def handle_feed_content(page, doc, html)
      @page = page
      @handled = false
      return false unless self.respond_to?(:on_handle_html_document) && self.process?
      return false if html && !self.html_may_apply?(html)

      self.on_handle_html_document doc
      self.handled ? true : false
    end

    # State this processor keeps for the page being processed, shared by
    # the page's markdown and html stages (e.g. definitions read in markdown
    # and applied to html). Held by Manager, saved with cached results and
    # released once the page is rendered. Keep it to plain data.
    def page_state
      Manager.page_state(@page, self.class.name)
    end

    # Put the processor in the state it was in after processing the page
    # whose cached result is being reused.
    def restore_from_cache(page, handled)
      @page = page
      @handled = handled
    end

    def on_handle_html_block(content, type)
      # default handle method
      content
    end

    # String based entry point, e.g. for html blocks. Delegates to
    # on_handle_html_document when the processor implements it, and only
    # re-serializes when the processor modified the document.
    def on_handle_html(content)
      return content unless self.respond_to? :on_handle_html_document

      handled = self.handled
      self.handled = false
      doc = Html.parse(content)
      self.on_handle_html_document doc
      modified = self.handled
      self.handled = handled || modified
      modified ? Html.serialize(doc) : content
    end

    def on_handled
      prefix = "#{page.site.source}/"
      file = page.path
      file = file[prefix.size..-1] if file.start_with?(prefix)
      return if @handled_files.has_key? file

      @handled_files[file] = true
      logger.debug file
    end

    # `[\s\S]` matches the same as `(?:.|\n)` without the slow alternation
    EXCLUSION_REGEXS = {
      # atomic: whitespace and word characters can't hold the closing
      # backticks, and retrying them made a stray fence rescan the page
      :code => /(((?<!\\)`+)(?>\s*)(?>\w*)([\s\S]*?)\2)/,
      # not an empty pair: a lone $$ line opens display math spanning lines
      :math => /(((?<!\\)\${1,2})[^\n]+?\2)/,
      :liquid_filter => /((?<!\\)((\{\{[^\n]*?\}\})|(\{%[^\n]*?%\})))/
    }.freeze

    # A character each exclusion needs; without it the regex can't match
    EXCLUSION_TRIGGERS = {
      EXCLUSION_REGEXS[:code] => '`',
      EXCLUSION_REGEXS[:math] => '$',
      EXCLUSION_REGEXS[:liquid_filter] => '{'
    }.freeze

    def exclusion_regexs()
      @exclusions.map { |type| EXCLUSION_REGEXS[type] }.compact
    end

    def pre_exclude(content, regexs = self.exclusion_regexs())
      @exclusion_store = []
      # group 1 of each regex is the text to hide
      regexs.each do |regex|
        trigger = EXCLUSION_TRIGGERS[regex]
        next if trigger && !content.include?(trigger)
        content = content.gsub(regex) do
          id = @exclusion_store.size
          @exclusion_store.push Regexp.last_match(1)
          "<!JEKYLL@#{object_id}@#{id}>"
        end
      end
      content
    end

    def post_exclude(content)
      store = @exclusion_store
      marker = /<!JEKYLL@#{object_id}@(\d+)>/
      # Restored text can hold the marker of an earlier exclusion (e.g. code
      # inside hidden math), so repeat until a pass restores nothing.
      until store.empty?
        restored = false
        content = content.gsub(marker) do
          match = store[Regexp.last_match(1).to_i]
          next Regexp.last_match(0) if match.nil?
          restored = true
          match
        end
        break unless restored
      end
      @exclusion_store = []
      content
    end

    def get_exclusion(id)
      result = nil
      match_data = id.match /<!JEKYLL@(.+)@(.+)>/
      unless match_data.nil?
        id = match_data[2].to_i
        result = {
          :id => id,
          :marker => match_data[0],
          :content => @exclusion_store[id]
        }
      end
      result
    end

    def self.escape_html(content)
      # escape link
      content.scan(/((https?:)?\/\/\S+\?[a-zA-Z0-9%\-_=\.&;]+)/) do |result|
        result = result[0]
        link = result.gsub('&amp;', '&')
        content = content.gsub(result, link)
      end
      content
    end

    # timeout: { 'open' => seconds to connect, 'read' => seconds to answer }
    def self.fetch_img_data(url, timeout = nil)
      Cache.fetch("img:#{url}") { request_img_data(url, timeout) }
    end

    HTTP_TIMEOUTS = { 'open' => 5, 'read' => 15 }.freeze

    # Errors of a server that can't be reached or doesn't answer, rather
    # than one answering with an error
    CONNECTION_ERRORS = [
      SocketError, SystemCallError, Timeout::Error, IOError, OpenSSL::SSL::SSLError
    ].freeze

    # Servers that couldn't be reached during the current build ("host:port")
    @@unreachable_hosts = {}

    # Status codes of the requests a server refused (4xx) during the
    # current build, by url: the request itself is wrong, e.g. an invalid
    # diagram, so a link to the url would show a broken image too
    @@refused_requests = {}

    def self.reset_unreachable_hosts
      @@unreachable_hosts = {}
      @@refused_requests = {}
    end

    # The status code the server refused url with, else nil
    def self.refused_status(url)
      @@refused_requests[url]
    end

    def self.http_timeouts(timeout)
      timeout = {} unless timeout.is_a?(Hash)
      HTTP_TIMEOUTS.to_h do |key, default|
        value = timeout[key] || timeout[key.to_sym]
        [key, value.is_a?(Numeric) && value.positive? ? value : default]
      end
    end

    # The status of a failed response, with its body when that is a short
    # message rather than a page or an (error) image
    def self.http_error(url, res)
      body = res.body.to_s.strip
      detail = body.empty? || body.length > 200 || body.start_with?('<') ? '' : ": #{body}"
      "#{url[0, 80]}#{'...' if url.length > 80} returned #{res.code}#{detail}"
    end

    # A server that can't be reached is tried once a build: each request
    # would otherwise wait for the timeout again
    def self.request_img_data(url, timeout = nil)
      uri = URI(url)
      host = "#{uri.host}:#{uri.port}"
      return if @@unreachable_hosts.key?(host)

      timeouts = http_timeouts(timeout)
      begin
        res = Net::HTTP.start(
          uri.host, uri.port,
          use_ssl: uri.scheme == 'https',
          open_timeout: timeouts['open'], read_timeout: timeouts['read']
        ) { |http| http.request(Net::HTTP::Get.new(uri)) }
        unless res.is_a?(Net::HTTPSuccess)
          @@refused_requests[url] = res.code.to_i if res.is_a?(Net::HTTPClientError)
          raise http_error(url, res)
        end

        content_type = res.header['Content-Type']
        raise 'Unknown content type!' if content_type.nil?

        content_body = res.body.force_encoding('UTF-8')
        return {
          'type' => content_type,
          'body' => content_body
        }
      rescue *CONNECTION_ERRORS => e
        @@unreachable_hosts[host] = true
        Logger.new(self.class_name).warn(
          "#{host} can't be reached (#{e.message}): skipping it for the rest of the build"
        )
        nil
      rescue StandardError => msg
        Logger.new(self.class_name).warn msg
        nil
      end
    end

    # Add css_class to an svg's attributes; an svg can already have a class
    # (e.g. Mermaid's "flowchart"), and a second class attribute is dropped.
    # With a label, the svg is an image named by it, unless it has its own
    # role and name.
    def self.svg_attrs_with_class(attrs, css_class, label = nil)
      unless label.nil? || label.empty?
        attrs += ' role="img"' unless attrs.match?(/\srole\s*=/i)
        attrs += " aria-label=\"#{CGI.escapeHTML(label)}\"" unless attrs.match?(/\saria-label(?:ledby)?\s*=/i)
      end
      return attrs if css_class.nil? || css_class.empty?

      existing = /\sclass="([^"]*)"/
      return " class=\"#{css_class}\"#{attrs}" unless attrs.match?(existing)

      attrs.sub(existing) { " class=\"#{css_class} #{Regexp.last_match(1)}\"" }
    end

    # An img tag (data 'type' 'url', or an image inlined as a data url) or
    # the svg itself, sanitized. data: 'class', 'alt' (the diagram's text
    # alternative), 'foreign_object' (keep the svg's html labels).
    def self.make_img_tag(data)
      css_class = data['class']
      type = data['type']
      body = data['body']
      alt = data['alt']
      if type == 'url'
        img_tag(css_class, body, alt)
      elsif type.include?('svg')
        body = body.gsub(/\<\?xml.*?\?>/, '').gsub(/<!--[^\0]*?-->/, '')
        sanitize_svg(body, foreign_object: data['foreign_object'])
          .sub(/<svg\b([^>]*)>/) { "<svg#{svg_attrs_with_class(Regexp.last_match(1), css_class, alt)}>" }
      else
        body = Base64.encode64(body)
        img_tag(css_class, "data:#{type};base64, #{body}", alt)
      end
    end

    def self.img_tag(css_class, src, alt)
      alt = alt.nil? ? '' : " alt=\"#{CGI.escapeHTML(alt)}\""
      "<img class=\"#{css_class}\" src=\"#{src}\"#{alt} loading=\"lazy\" decoding=\"async\">"
    end

    # Only an svg holding one of these is parsed: a clean one is left as is
    SVG_RISK = /script|foreignobject|\son\w+\s*=|href|<(?:set|animate)|<(?:iframe|object|embed)/i.freeze
    # elements an svg from elsewhere can't bring into the page
    SVG_UNSAFE = %w[script iframe object embed].freeze

    # An svg from a server (or a local renderer) without what could run
    # script in the page: script elements, event handler attributes,
    # javascript: links and animations setting a link; foreignObject (html
    # inside the svg) too, unless foreign_object keeps it (Mermaid's and
    # D2's labels), cleaned the same way. Parsed as the browser will parse
    # the inlined svg: as html.
    def self.sanitize_svg(svg, foreign_object: false)
      svg = strip_style_imports(svg)
      return svg unless svg.match?(SVG_RISK)

      fragment = Nokogiri::HTML5.fragment(svg)
      changed = false
      fragment.traverse do |node|
        next unless node.element?

        if unsafe_svg_node?(node, foreign_object)
          node.unlink
          changed = true
          next
        end
        node.attribute_nodes.each do |attr|
          next unless unsafe_svg_attribute?(attr)

          attr.unlink
          changed = true
        end
      end
      changed ? fragment.to_html : svg
    end

    STYLE_ELEMENT = %r{(<style\b[^>]*>)(.*?)(</style\s*>)}im.freeze
    STYLE_IMPORT = /@import\s+(?:url\(\s*(?:"[^"]*"|'[^']*'|[^)]*)\s*\)|"[^"]*"|'[^']*')[^;{}]*;?/i.freeze

    # The svg without @import rules in its styles: an inlined svg would
    # make every reader load a stylesheet from another site (e.g. Mermaid's
    # Font Awesome), which a Content Security Policy blocks
    def self.strip_style_imports(svg)
      return svg unless svg.match?(/@import/i)

      svg.gsub(STYLE_ELEMENT) do
        match = Regexp.last_match
        "#{match[1]}#{match[2].gsub(STYLE_IMPORT, '')}#{match[3]}"
      end
    end

    def self.unsafe_svg_node?(node, foreign_object)
      name = node.name.downcase
      return true if SVG_UNSAFE.include?(name)
      return true if name == 'foreignobject' && !foreign_object

      %w[set animate].include?(name) && node['attributeName'].to_s.match?(/href/i)
    end

    def self.unsafe_svg_attribute?(attr)
      # xlink:href as well as href
      name = attr.name.downcase.sub(/\A.*:/, '')
      return true if name.start_with?('on')

      name == 'href' && attr.value.gsub(/[\x00-\x20]/, '').downcase.start_with?('javascript:')
    end

    def self.handle_bang_link(
      content,
      url = '(https?:)?\\/\\/.*',
      title = '("(.*)".*){0,1}',
      &block
    )
      # pre-handle reference-style links
      regex = /(\[(.*)\]:\s*(#{url}\s*#{title}))/
      content.scan regex do |match_data|
        match = match_data[0]
        ref_name = match_data[1]
        ref_value = match_data[2]
        content = content.gsub(match, '')
          .gsub(/\!\[(.*)\]\s*\[#{ref_name}\]/,
            "![\1](#{ref_value})")
      end

      # handle inline-style links
      regex = /(\!\[(.*)\]\(.*#{url}\s*#{title}\))/
      content.scan regex do |match_data|
        url = match_data[2]
        title = match_data[6]
        block.call(url, title)
      end
    end
  end

  Jekyll::Hooks.register(:site, :after_reset) { Processor.reset_unreachable_hosts }
end
