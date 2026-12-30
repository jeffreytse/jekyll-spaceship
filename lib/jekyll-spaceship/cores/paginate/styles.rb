# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # The default styles of pagination's markup, which PaginateProcessor
    # adds to the pages that use it: {% pagination %} (Navigation) with its
    # `more` styles (More), {% list_nav %} (ListNav) and the built-in list
    # (Layouts). dark: :on, :auto (as the system) or :off (light only).
    module Styles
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

      # The navs of {% pagination %} with class `p`
      def self.nav(p, dark)
        ".#{p}{#{vars(p, LIGHT).chomp(';')}}#{dark_css(nav_dark(p), dark)}" \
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
          "#{more(p)}" \
          "@media (forced-colors:active){.#{p}-current{border:2px solid Highlight}.#{p}-gap>span{border-color:Canvas}}"
      end

      # The button and status of the `more` styles, in the nav; its page
      # links hidden. Button text 5.2:1 (light), 6.5:1 (dark); no motion.
      def self.more(p)
        ".#{p}-list[hidden]{display:none}" \
          ".#{p}-more{display:flex;flex-wrap:wrap;align-items:center;gap:.5rem 1rem;margin:1rem 0}" \
          ".#{p}-more-button{box-sizing:border-box;min-width:2.75em;min-height:2.75em;padding:.5em 1.25em;" \
          "font:inherit;line-height:1.5;border:1px solid var(--#{p}-accent);border-radius:.375em;" \
          "background:var(--#{p}-accent);color:var(--#{p}-on-accent);cursor:pointer}" \
          ".#{p}-more-button:hover{text-decoration:underline}" \
          ".#{p}-more-button:focus-visible{outline:2px solid var(--#{p}-accent);outline-offset:2px}" \
          ".#{p}-status{margin:0;color:var(--#{p}-muted)}"
      end

      # The navs of {% list_nav %} with class `p`, in the colours of
      # {% pagination %}
      def self.list_nav(p, dark)
        ".#{p}{#{vars(p, LIGHT).chomp(';')};margin:1.5rem 0}#{dark_css(nav_dark(p), dark)}" \
          ".#{p}-position{margin:0 0 .5rem;color:var(--#{p}-muted)}" \
          ".#{p}-position a{color:var(--#{p}-color)}" \
          ".#{p}-list{display:flex;flex-wrap:wrap;justify-content:space-between;gap:.5rem;list-style:none;margin:0;padding:0}" \
          ".#{p}-item{margin:0;max-width:100%}.#{p}-next{margin-left:auto;text-align:right}" \
          ".#{p}-link{display:inline-flex;flex-direction:column;justify-content:center;box-sizing:border-box;" \
          "min-height:2.75em;padding:.25em .75em;border:1px solid var(--#{p}-border);border-radius:.375em;" \
          "line-height:1.4;text-decoration:none;color:var(--#{p}-color)}" \
          ".#{p}-label{font-size:.875em;color:var(--#{p}-muted)}" \
          "a.#{p}-link:hover,a.#{p}-link:focus-visible{background:var(--#{p}-hover)}" \
          "a.#{p}-link:focus-visible,.#{p}-position a:focus-visible{outline:2px solid var(--#{p}-accent);outline-offset:2px}"
      end

      # The built-in list, and the built-in page (:root.spaceship-page):
      # light unless dark is asked for, then on its own background; links
      # at least 44px tall. Only the list's own links are styled: a
      # `.spaceship-list a` rule would outrank the navigation's current page.
      def self.list(dark)
        dark_rule = ":root.spaceship-page,.spaceship-list{#{vars('spaceship-list', LIST_DARK)}}:root.spaceship-page{color-scheme:dark}" \
                    '.spaceship-list{background:var(--spaceship-list-background);color:var(--spaceship-list-text);' \
                    'padding:.5rem 1rem;border-radius:.5em}'
        ":root.spaceship-page,.spaceship-list{#{vars('spaceship-list', LIST_LIGHT).chomp(';')}}#{dark_css(dark_rule, dark)}" \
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

      # The custom properties `--prefix-name:value;` of colours
      def self.vars(prefix, values)
        values.map { |name, value| "--#{prefix}-#{name}:#{value};" }.join
      end

      # A nav's dark colours, on its own background
      def self.nav_dark(p)
        ".#{p}{#{vars(p, DARK)}background:#0d1117;padding:.25rem .5rem;border-radius:.5em}"
      end

      # The dark rule as asked for: always (:on), as the system (:auto), or
      # not at all
      def self.dark_css(rule, dark)
        { on: rule, auto: "@media (prefers-color-scheme:dark){#{rule}}" }.fetch(dark, '')
      end

      private_class_method :vars, :nav_dark, :dark_css
    end
  end
end
