# frozen_string_literal: true

require 'digest'

module Jekyll::Spaceship
  # Pagination (see cores/paginate.rb). The pages are made by
  # Paginate::Generator while this processor is in the processors list;
  # it does nothing unless the site has pagination config. In pages, it
  # adds the default styles (Paginate::Styles) of {% pagination %},
  # {% list_nav %} and the built-in list where they are used, the script
  # of the `more` styles (Paginate::More) and, if asked, the canonical,
  # description and prev / next tags of paginated pages that don't have
  # them.
  class PaginateProcessor < Processor
    priority :lowest

    MARK = Paginate::Marks::NAV
    ASSET_MARK = Paginate::Marks::ASSET
    LIST_MARK = Paginate::Layouts::MARK
    MORE_MARK = Paginate::More::MARK
    LIST_NAV_MARK = Paginate::ListNav::MARK

    def self.config
      {
        # defaults of `paginate:` front matter (Paginate::Settings::DEFAULTS)
        'defaults' => {},
        # add the default styles to pages with {% pagination %}: true (light),
        # false, or { dark: true } (dark) or { dark: auto } (as the system)
        'css' => true,
        # defaults of {% pagination %} (Paginate::Navigation::DEFAULTS)
        'navigation' => {},
        # paginated pages without a source file (Paginate::ConfigPage)
        'pages' => [],
        # tags in the <head> of paginated pages, unless it has them already:
        # head: <link rel="canonical"> and <meta name="description">;
        # rel_links: <link rel="prev"> and <link rel="next">
        'seo' => { 'head' => false, 'rel_links' => false }
      }
    end

    def process?
      Type.html?(output_ext) && Manager.page_uses?(@page, self)
    end

    def html_may_apply?(html)
      html.include?(MORE_MARK) || seo_page? ||
        (config['css'] != false && (html.include?(MARK) || html.include?(LIST_MARK) || html.include?(LIST_NAV_MARK)))
    end

    def on_handle_html_document(doc)
      body = Html.body(doc) || doc
      navs = body.css("nav[#{MARK}]")
      lists = body.css("[#{LIST_MARK}]")
      list_navs = body.css("nav[#{LIST_NAV_MARK}]")

      script = navs.any? { |nav| nav[MORE_MARK] } && add_script(doc, body)
      styled = config['css'] != false && !(navs.empty? && lists.empty? && list_navs.empty?) &&
               add_css(doc, styles(navs, lists, list_navs))
      tagged = seo_page? && add_head_tags(doc)
      self.handled = script || styled || tagged
    end

    # Pages of one paginated page can have the same text: keep their
    # cached results apart, and out of date once their items change. A
    # list item's output depends on its place in its lists. The tags in
    # <head> depend on the description and the number of pages.
    def cache_dependency(page, _event)
      pager = page.respond_to?(:pager) ? page.pager : nil
      return Paginate::Lists.cache_key(page) unless pager.is_a?(Paginate::Paginator)

      parts = pager.cache_parts
      parts += ['head', page.data['description'].to_s] if seo['head'] == true
      parts += ['total', pager.total_pages.to_s] if seo['head'] == true || seo['rel_links'] == true
      "paginate:#{page.url}:#{pager.page}:#{Digest::SHA256.hexdigest(parts.join("\0"))}"
    end

    private

    def seo
      value = config['seo']
      value.is_a?(Hash) ? value : {}
    end

    def seo_page?
      pager = @page.respond_to?(:pager) ? @page.pager : nil
      pager.is_a?(Paginate::Pager) && (seo['head'] == true || seo['rel_links'] == true)
    end

    # The tags the head doesn't have yet
    def add_head_tags(doc)
      head = doc.at('head')
      return false if head.nil?

      tags = []
      if seo['head'] == true
        tags << link(doc, 'canonical', @page.url.sub(%r{/index\.html\z}, '/')) unless head.at('link[rel~="canonical"]')
        description = @page.data['description']
        if description.is_a?(String) && !description.strip.empty? && !head.at('meta[name="description"]')
          tags << doc.create_element('meta', name: 'description', content: description.strip)
        end
      end
      tags.concat(rel_links(doc, head)) if seo['rel_links'] == true
      tags.each { |tag| head.add_child(tag) }
      !tags.empty?
    end

    def rel_links(doc, head)
      pager = @page.pager
      return [] if pager.links.nil?

      num = pager.page
      [['prev', num > 1 ? num - 1 : nil], ['next', num < pager.total_pages.to_i ? num + 1 : nil]].filter_map do |rel, to|
        link(doc, rel, pager.link(to)) if to && !head.at("link[rel~=\"#{rel}\"]")
      end
    end

    # A link to a page of the site: absolute when the site has a url
    def link(doc, rel, path)
      site = @page.site.config
      href = File.join('/', site['baseurl'].to_s, path)
      href = site['url'].to_s.chomp('/') + href unless site['url'].to_s.empty?
      doc.create_element('link', rel: rel, href: href)
    end

    def styles(navs, lists, list_navs)
      dark = dark_mode
      prefixes = ->(elements) { elements.map { |nav| nav['class'].to_s.split.first }.compact.uniq }
      css = prefixes.call(navs).map { |prefix| Paginate::Styles.nav(prefix, dark) }.join
      css += prefixes.call(list_navs).map { |prefix| Paginate::Styles.list_nav(prefix, dark) }.join
      css + (lists.empty? ? '' : Paginate::Styles.list(dark))
    end

    # Once, at the end of the body: after the list and its navigation
    def add_script(doc, body)
      return false if body.at("script[#{ASSET_MARK}]")

      script = doc.create_element('script', Paginate::More::SCRIPT)
      script['data-spaceship'] = 'pagination'
      body.add_child(script)
      true
    end

    # Before the site's own styles, so they can override these
    def add_css(doc, css)
      head = doc.at('head')
      return false if head.nil? || head.at("style[#{ASSET_MARK}]")

      style = doc.create_element('style', css)
      style['data-spaceship'] = 'pagination'
      first = head.at('link[rel~="stylesheet"], style')
      first ? first.add_previous_sibling(style) : head.add_child(style)
      true
    end

    # `css: { dark: true }`: dark; `dark: auto`: as the system; otherwise
    # light only
    def dark_mode
      setting = config['css']
      dark = setting.is_a?(Hash) ? setting['dark'] : nil
      return :auto if dark.to_s.strip.casecmp?('auto')

      dark == true ? :on : :off
    end
  end
end
