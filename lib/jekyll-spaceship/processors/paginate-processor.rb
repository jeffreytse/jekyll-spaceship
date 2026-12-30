# frozen_string_literal: true

require 'digest'

module Jekyll::Spaceship
  # Pagination (see cores/paginate.rb). The pages are made by
  # Paginate::Generator while this processor is in the processors list;
  # it does nothing unless the site has pagination config. In pages, it
  # adds the default styles of {% pagination %} where it is used.
  class PaginateProcessor < Processor
    priority :lowest

    MARK = 'data-spaceship="pagination"'

    # Text contrast (WCAG), light on white: links and current page 5.2:1,
    # muted 6.1:1, links on hover 4.9:1; dark on its own background: links
    # 6.1:1, muted 6.5:1, current page 6.5:1, links on hover 5.6:1
    LIGHT = { 'border' => '#d1d9e0', 'color' => '#0969da', 'muted' => '#59636e', 'hover' => '#f6f8fa',
              'accent' => '#0969da', 'on-accent' => '#fff' }.freeze
    DARK = { 'border' => '#3d444d', 'color' => '#4493f8', 'muted' => '#9198a1', 'hover' => '#151b23',
             'accent' => '#1158c7', 'on-accent' => '#fff' }.freeze

    def self.config
      {
        # defaults of `paginate:` front matter (Paginate::Settings::DEFAULTS)
        'defaults' => {},
        # add the default styles to pages with {% pagination %}: true (light),
        # false, or { dark: true } (dark) or { dark: auto } (as the system)
        'css' => true,
        # defaults of {% pagination %} (Paginate::Navigation::DEFAULTS)
        'navigation' => {}
      }
    end

    def process?
      Type.html?(output_ext) && Manager.page_uses?(@page, self)
    end

    def html_may_apply?(html)
      config['css'] != false && html.include?(MARK)
    end

    def on_handle_html_document(doc)
      navs = (Html.body(doc) || doc).css("nav[#{MARK}]")
      return if navs.empty?

      self.handled = add_css(doc, navs.map { |nav| nav['class'].to_s.split.first }.compact.uniq)
    end

    # Pages of one paginated page can have the same text: keep their
    # cached results apart, and out of date once their items change.
    def cache_dependency(page, _event)
      pager = page.respond_to?(:pager) ? page.pager : nil
      return unless pager.is_a?(Paginate::Pager)

      items = Array(pager.posts).map { |item| item.respond_to?(:url) ? item.url : item.to_s }
      "paginate:#{page.url}:#{pager.page}:#{Digest::SHA256.hexdigest(items.join("\0"))}"
    end

    private

    # Before the site's own styles, so they can override these
    def add_css(doc, prefixes)
      head = doc.at('head')
      return false if head.nil? || head.at("style[#{MARK}]")

      style = doc.create_element('style', prefixes.map { |prefix| css(prefix, dark_mode) }.join)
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
        "@media (forced-colors:active){.#{p}-current{border:2px solid Highlight}.#{p}-gap>span{border-color:Canvas}}"
    end
  end
end
