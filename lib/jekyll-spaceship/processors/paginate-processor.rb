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

    def self.config
      {
        # add the default styles to pages with {% pagination %}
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

      style = doc.create_element('style', prefixes.map { |prefix| css(prefix) }.join)
      style['data-spaceship'] = 'pagination'
      first = head.at('link[rel~="stylesheet"], style')
      first ? first.add_previous_sibling(style) : head.add_child(style)
      true
    end

    def css(p)
      ".#{p}{--#{p}-border:#d1d9e0;--#{p}-color:#0969da;--#{p}-muted:#59636e;" \
        "--#{p}-hover:#f6f8fa;--#{p}-accent:#0969da;--#{p}-on-accent:#fff}" \
        "@media (prefers-color-scheme:dark){.#{p}{--#{p}-border:#3d444d;--#{p}-color:#4493f8;" \
        "--#{p}-muted:#9198a1;--#{p}-hover:#151b23;--#{p}-accent:#1f6feb}}" \
        ".#{p}-list{display:flex;flex-wrap:wrap;gap:.25rem;list-style:none;margin:1rem 0;padding:0}" \
        ".#{p}-item{margin:0}" \
        ".#{p}-link,.#{p}-gap>span{display:inline-block;box-sizing:border-box;min-width:2.25em;" \
        "padding:.25em .65em;border:1px solid var(--#{p}-border);border-radius:.375em;" \
        "line-height:1.5;text-align:center;text-decoration:none;color:var(--#{p}-color)}" \
        "a.#{p}-link:hover,a.#{p}-link:focus-visible{background:var(--#{p}-hover)}" \
        ".#{p}-gap>span{border-color:transparent;color:var(--#{p}-muted)}" \
        ".#{p}-current,a.#{p}-current:hover{background:var(--#{p}-accent);" \
        "border-color:var(--#{p}-accent);color:var(--#{p}-on-accent)}" \
        ".#{p}-disabled{color:var(--#{p}-muted);opacity:.6}"
    end
  end
end
