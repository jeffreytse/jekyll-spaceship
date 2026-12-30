# frozen_string_literal: true

require 'digest'

module Jekyll::Spaceship
  # Pagination (see cores/paginate.rb). The pages are made by
  # Paginate::Generator while this processor is in the processors list;
  # it does nothing unless the site has pagination config. In pages, it
  # adds the default styles of {% pagination %} and of the built-in list
  # (Paginate::Layouts) where they are used, the script of its `more`
  # styles (Paginate::More) and, if asked, the canonical, description and
  # prev / next tags of paginated pages that don't have them.
  class PaginateProcessor < Processor
    priority :lowest

    MARK = 'data-spaceship="pagination"'
    LIST_MARK = Paginate::Layouts::MARK
    MORE_MARK = Paginate::More::MARK
    LIST_NAV_MARK = Paginate::ListNav::MARK

    # Text contrast (WCAG), light on white: links and current page 5.2:1,
    # muted 6.1:1, links on hover 4.9:1; dark on its own background: links
    # 6.1:1, muted 6.5:1, current page 6.5:1, links on hover 5.6:1
    LIGHT = { 'border' => '#d1d9e0', 'color' => '#0969da', 'muted' => '#59636e', 'hover' => '#f6f8fa',
              'accent' => '#0969da', 'on-accent' => '#fff' }.freeze
    DARK = { 'border' => '#3d444d', 'color' => '#4493f8', 'muted' => '#9198a1', 'hover' => '#151b23',
             'accent' => '#1158c7', 'on-accent' => '#fff' }.freeze

    # The built-in list, light on white: text 15.8:1, links 5.2:1, muted
    # 6.1:1; dark on its own background: text 16.0:1, links 6.1:1, muted
    # 6.5:1
    LIST_LIGHT = { 'text' => '#1f2328', 'link' => '#0969da', 'muted' => '#59636e', 'border' => '#d1d9e0',
                   'background' => '#fff' }.freeze
    LIST_DARK = { 'text' => '#e6edf3', 'link' => '#4493f8', 'muted' => '#9198a1', 'border' => '#3d444d',
                  'background' => '#0d1117' }.freeze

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
      return Paginate::Neighbours.cache_key(page) unless pager.is_a?(Paginate::Pager)

      parts = if pager.respond_to?(:cache_parts)
                pager.cache_parts
              else
                Array(pager.posts).map { |item| item.respond_to?(:url) ? item.url : item.to_s }
              end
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
      css = prefixes.call(navs).map { |prefix| css(prefix, dark) }.join
      css += prefixes.call(list_navs).map { |prefix| Paginate::ListNav.css(prefix, dark, LIGHT, DARK) }.join
      css + (lists.empty? ? '' : list_css(dark))
    end

    # Once, at the end of the body: after the list and its navigation
    def add_script(doc, body)
      return false if body.at("script[data-spaceship=\"#{Paginate::More::SCRIPT_MARK}\"]")

      script = doc.create_element('script', Paginate::More::SCRIPT)
      script['data-spaceship'] = Paginate::More::SCRIPT_MARK
      body.add_child(script)
      true
    end

    # Before the site's own styles, so they can override these
    def add_css(doc, css)
      head = doc.at('head')
      return false if head.nil? || head.at("style[#{MARK}]")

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

    def css(p, dark)
      colors = ->(values) { values.map { |name, value| "--#{p}-#{name}:#{value};" }.join }
      dark_rule = ".#{p}{#{colors.call(DARK)}background:#0d1117;padding:.25rem .5rem;border-radius:.5em}"
      dark_css = { on: dark_rule, auto: "@media (prefers-color-scheme:dark){#{dark_rule}}" }.fetch(dark, '')
      ".#{p}{#{colors.call(LIGHT).chomp(';')}}#{dark_css}" \
        ".#{p}-list{display:flex;flex-wrap:wrap;gap:.25rem;list-style:none;margin:1rem 0;padding:0}" \
        ".#{p}-item{margin:0}" \
        ".#{p}-link,.#{p}-gap>span{display:inline-flex;align-items:center;justify-content:center;" \
        "box-sizing:border-box;min-width:2.75em;min-height:2.75em;padding:.25em .75em;" \
        "border:1px solid var(--#{p}-border);border-radius:.375em;line-height:1.5;" \
        "text-decoration:none;color:var(--#{p}-color)}" \
        "a.#{p}-link:hover,a.#{p}-link:focus-visible{background:var(--#{p}-hover)}" \
        "a.#{p}-link:focus-visible{outline:2px solid var(--#{p}-accent);outline-offset:2px}" \
        ".#{p}-gap>span{border-color:transparent;color:var(--#{p}-muted)}" \
        ".#{p}-current{font-weight:600}" \
        ".#{p}-current,a.#{p}-current:hover{background:var(--#{p}-accent);" \
        "border-color:var(--#{p}-accent);color:var(--#{p}-on-accent)}" \
        ".#{p}-disabled{color:var(--#{p}-muted);border-style:dashed}" \
        "#{more_css(p)}" \
        "@media (forced-colors:active){.#{p}-current{border:2px solid Highlight}.#{p}-gap>span{border-color:Canvas}}"
    end

    # The button and status of the `more` styles, in the nav; its page
    # links hidden. Button text 5.2:1 (light), 6.5:1 (dark); no motion.
    def more_css(p)
      ".#{p}-list[hidden]{display:none}" \
        ".#{p}-more{display:flex;flex-wrap:wrap;align-items:center;gap:.5rem 1rem;margin:1rem 0}" \
        ".#{p}-more-button{box-sizing:border-box;min-width:2.75em;min-height:2.75em;padding:.5em 1.25em;" \
        "font:inherit;line-height:1.5;border:1px solid var(--#{p}-accent);border-radius:.375em;" \
        "background:var(--#{p}-accent);color:var(--#{p}-on-accent);cursor:pointer}" \
        ".#{p}-more-button:hover{text-decoration:underline}" \
        ".#{p}-more-button:focus-visible{outline:2px solid var(--#{p}-accent);outline-offset:2px}" \
        ".#{p}-status{margin:0;color:var(--#{p}-muted)}"
    end

    # The built-in list, and the built-in page (:root.spaceship-page):
    # light unless dark is asked for, then on its own background; links
    # at least 44px tall. Only the list's own links are styled: a
    # `.spaceship-list a` rule would outrank the navigation's current page.
    def list_css(dark)
      vars = ->(values) { values.map { |name, value| "--spaceship-list-#{name}:#{value};" }.join }
      dark_rule = ":root.spaceship-page,.spaceship-list{#{vars.call(LIST_DARK)}}:root.spaceship-page{color-scheme:dark}" \
                  '.spaceship-list{background:var(--spaceship-list-background);color:var(--spaceship-list-text);' \
                  'padding:.5rem 1rem;border-radius:.5em}'
      dark_css = { on: dark_rule, auto: "@media (prefers-color-scheme:dark){#{dark_rule}}" }.fetch(dark, '')
      ":root.spaceship-page,.spaceship-list{#{vars.call(LIST_LIGHT).chomp(';')}}#{dark_css}" \
        ':root.spaceship-page{background:var(--spaceship-list-background);color:var(--spaceship-list-text);' \
        'font-family:system-ui,-apple-system,"Segoe UI",sans-serif;line-height:1.5}' \
        '.spaceship-page body{max-width:46rem;margin:0 auto;padding:2rem 1rem}' \
        '.spaceship-list-item-title a,.spaceship-list-group a{color:var(--spaceship-list-link)}' \
        '.spaceship-list-item-title a:focus-visible,.spaceship-list-group a:focus-visible' \
        '{outline:2px solid var(--spaceship-list-link);outline-offset:2px}' \
        '.spaceship-list-items,.spaceship-list-groups{list-style:none;margin:1rem 0;padding:0}' \
        '.spaceship-list-item{padding:.75rem 0;border-bottom:1px solid var(--spaceship-list-border)}' \
        '.spaceship-list-item-title{font-size:1.25em;margin:0}' \
        '.spaceship-list-item-title a,.spaceship-list-group a{display:inline-flex;align-items:center;min-height:2.75rem}' \
        '.spaceship-list-date{display:block;color:var(--spaceship-list-muted);font-size:.875em}' \
        '.spaceship-list-excerpt>:last-child{margin-bottom:0}' \
        '.spaceship-list-group{display:flex;justify-content:space-between;align-items:center;gap:1rem;' \
        'border-bottom:1px solid var(--spaceship-list-border)}' \
        '.spaceship-list-count{color:var(--spaceship-list-muted);font-variant-numeric:tabular-nums}' \
        '.spaceship-list-sr{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0);' \
        'clip-path:inset(50%);white-space:nowrap}'
    end
  end
end
