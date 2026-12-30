# frozen_string_literal: true

require 'cgi'

module Jekyll::Spaceship
  # Keyboard keys as MkDocs writes them (pymdownx.keys): ++ctrl+alt+del++
  # becomes <kbd> keys with the same markup, ++"Any Text"++ a custom key.
  # Not enabled by default.
  class KeysProcessor < Processor
    def self.config
      {
        # add the default styles to pages with keys
        'css' => true,
        # class of the element holding the keys
        'class' => 'keys',
        # text between keys; empty for none
        'separator' => '+'
      }
    end

    # Key names and display names, from pymdownx.keys' keymap_db (mouse,
    # browser and media keys left out)
    KEYMAP = {
      'space' => 'Space',
      # punctuation
      'backslash' => '\\', 'bar' => '|', 'brace-left' => '{', 'brace-right' => '}',
      'bracket-left' => '[', 'bracket-right' => ']', 'colon' => ':', 'comma' => ',',
      'double-quote' => '"', 'equal' => '=', 'exclam' => '!', 'grave' => '`',
      'greater' => '>', 'less' => '<', 'minus' => '-', 'period' => '.', 'plus' => '+',
      'question' => '?', 'semicolon' => ';', 'single-quote' => "'", 'slash' => '/',
      'tilde' => '~', 'underscore' => '_',
      # navigation
      'arrow-up' => 'Up', 'arrow-down' => 'Down', 'arrow-left' => 'Left',
      'arrow-right' => 'Right', 'page-up' => 'Page Up', 'page-down' => 'Page Down',
      'home' => 'Home', 'end' => 'End',
      # editing
      'backspace' => 'Backspace', 'delete' => 'Del', 'insert' => 'Ins', 'tab' => 'Tab',
      'backtab' => 'Back Tab',
      # actions
      'break' => 'Break', 'caps-lock' => 'Caps Lock', 'clear' => 'Clear',
      'context-menu' => 'Menu', 'eject' => 'Eject', 'enter' => 'Enter',
      'escape' => 'Esc', 'help' => 'Help', 'print-screen' => 'Print Screen',
      'scroll-lock' => 'Scroll Lock', 'num-lock' => 'Num Lock', 'power' => 'Power',
      # modifiers
      'alt' => 'Alt', 'alt-graph' => 'AltGr', 'command' => 'Cmd', 'control' => 'Ctrl',
      'function' => 'Fn', 'meta' => 'Meta', 'option' => 'Option', 'shift' => 'Shift',
      'super' => 'Super', 'windows' => 'Win',
      'left-alt' => 'Left Alt', 'left-command' => 'Left Command',
      'left-control' => 'Left Ctrl', 'left-meta' => 'Left Meta',
      'left-option' => 'Left Option', 'left-shift' => 'Left Shift',
      'left-super' => 'Left Super', 'left-windows' => 'Left Win',
      'right-alt' => 'Right Alt', 'right-command' => 'Right Command',
      'right-control' => 'Right Ctrl', 'right-meta' => 'Right Meta',
      'right-option' => 'Right Option', 'right-shift' => 'Right Shift',
      'right-super' => 'Right Super', 'right-windows' => 'Right Win'
    }.merge(
      ('0'..'9').to_h { |c| [c, c] },
      ('a'..'z').to_h { |c| [c, c.upcase] },
      (1..24).to_h { |n| ["f#{n}", "F#{n}"] }
    ).freeze

    # Other names for keys, from pymdownx.keys
    ALIASES = {
      'altgr' => 'alt-graph', 'apps' => 'context-menu', 'back' => 'backspace',
      'bksp' => 'backspace', 'bktab' => 'backtab', 'cancel' => 'break',
      'capital' => 'caps-lock', 'clr' => 'clear', 'cmd' => 'command',
      'cplk' => 'caps-lock', 'ctrl' => 'control', 'del' => 'delete',
      'down' => 'arrow-down', 'esc' => 'escape', 'return' => 'enter',
      'fn' => 'function', 'hyphen' => 'minus', 'ins' => 'insert',
      'lalt' => 'left-alt', 'lcmd' => 'left-command', 'lctrl' => 'left-control',
      'left' => 'arrow-left', 'left-cmd' => 'left-command', 'left-ctrl' => 'left-control',
      'left-opt' => 'left-option', 'left-win' => 'left-windows', 'lopt' => 'left-option',
      'lshift' => 'left-shift', 'lwin' => 'left-windows', 'menu' => 'context-menu',
      'next' => 'page-down', 'numlk' => 'num-lock', 'opt' => 'option',
      'page-dn' => 'page-down', 'pg-dn' => 'page-down', 'pg-up' => 'page-up',
      'pipe' => 'bar', 'prior' => 'page-up', 'prtsc' => 'print-screen',
      'ralt' => 'right-alt', 'rcmd' => 'right-command', 'rctrl' => 'right-control',
      'right' => 'arrow-right', 'right-cmd' => 'right-command',
      'right-ctrl' => 'right-control', 'right-opt' => 'right-option',
      'right-win' => 'right-windows', 'ropt' => 'right-option', 'rshift' => 'right-shift',
      'rwin' => 'right-windows', 'scroll' => 'scroll-lock', 'spc' => 'space',
      'tabulator' => 'tab', 'up' => 'arrow-up', 'win' => 'windows'
    }.freeze

    # Symbols the default css shows before (or after) key names, as MkDocs
    # Material shows them
    SYMBOLS = {
      %w[alt left-alt right-alt] => '2387',
      %w[command left-command right-command] => '2318',
      %w[control left-control right-control] => '2303',
      %w[meta left-meta right-meta] => '25C6',
      %w[option left-option right-option] => '2325',
      %w[shift left-shift right-shift] => '21E7',
      %w[super left-super right-super] => '2756',
      %w[windows left-windows right-windows] => '229E',
      %w[arrow-up] => '2191', %w[arrow-down] => '2193',
      %w[arrow-left] => '2190', %w[arrow-right] => '2192',
      %w[backspace] => '232B', %w[backtab] => '21E4', %w[caps-lock] => '21EA',
      %w[clear] => '2327', %w[context-menu] => '2630', %w[delete] => '2326',
      %w[eject] => '23CF', %w[end] => '2913', %w[escape] => '238B',
      %w[home] => '2912', %w[insert] => '2380', %w[page-up] => '21DE',
      %w[page-down] => '21DF', %w[print-screen] => '2399'
    }.freeze
    SYMBOLS_AFTER = { %w[tab] => '21E5', %w[enter] => '23CE' }.freeze

    # a key name, or any text in double or single quotes (\ escapes)
    KEY = %q{(?:[\w-]+|"(?:\\\\.|[^\\\\"])+"|'(?:\\\\.|[^\\\\'])+')}
    # ++key+key++, not part of a longer run of + or glued to a word
    # (C++, a++b++c)
    SEQUENCE = /(?<![\w+\\])\+\+(#{KEY}(?:\+#{KEY})*?)\+\+(?![\w+])/.freeze
    TOKEN = /#{KEY}/.freeze
    QUOTED = /\A(["'])(.*)\1\z/m.freeze

    # \++ keeps two plus signs as text
    ESCAPE = /(?<!\\)\\\+\+/.freeze

    # no keys in code, or in elements holding no Markdown text
    SKIPPED_TAGS = %w(code pre kbd samp script style textarea svg math).freeze

    def markdown_may_apply?(content)
      content.include?('++')
    end

    def html_may_apply?(html)
      html.include?('++')
    end

    # Kramdown would drop the backslash of \++ and turn the quotes of
    # ++"My Key"++ into curly ones (and read Markdown inside them), so
    # both are settled here, where code is hidden.
    def on_handle_markdown(content)
      # an escaped ++ is split by an empty comment, so no keys start there
      content = content.gsub(ESCAPE) do
        self.handled = true
        '+<!---->+'
      end
      # quoted keys are written as character references, which Kramdown
      # leaves alone and the html stage reads as the quoted text
      content.gsub(SEQUENCE) do |match|
        next match if !match.match?(/["']/) || match.include?('<!JEKYLL@')

        self.handled = true
        match.gsub(TOKEN) { |token| token.match?(/\A["']/) ? encode(token) : token }
      end
    end

    def on_handle_html_document(doc)
      body = Html.body(doc)
      return if body.nil?

      rendered = false
      body.xpath('.//text()').each do |node|
        next unless node.content.include?('++')
        next if node.ancestors.any? { |a| SKIPPED_TAGS.include?(a.name) }

        html = render_keys(node.content)
        next if html.nil?

        node.replace(Html.fragment_for(node, html))
        self.handled = rendered = true
      end
      add_css(doc) if rendered && config['css'] != false
    end

    private

    def klass
      config['class'].to_s.strip.empty? ? 'keys' : config['class'].to_s.strip
    end

    def encode(text)
      text.gsub(/[^A-Za-z0-9 ]/) { |c| "&##{c.ord};" }
    end

    # Escaped html with keys rendered, or nil if there are none.
    def render_keys(text)
      html = +''
      last = 0
      text.scan(SEQUENCE) do
        match = Regexp.last_match
        html << h(text[last...match.begin(0)]) << keys_html(match[1])
        last = match.end(0)
      end
      return nil if last.zero?

      html << h(text[last..])
    end

    def keys_html(sequence)
      separator = config['separator'].to_s
      kbds = sequence.scan(TOKEN).map { |token| kbd_html(token) }
      joint = separator.empty? ? '' : "<span>#{h separator}</span>"
      "<span class=\"#{h klass}\">#{kbds.join(joint)}</span>"
    end

    def kbd_html(token)
      quoted = token.match(QUOTED)
      return "<kbd>#{h quoted[2].gsub(/\\(.)/m, '\1').strip}</kbd>" if quoted

      name = token.downcase
      name = ALIASES.fetch(name, name) unless KEYMAP.key?(name)
      return "<kbd>#{h token[0].upcase + token[1..]}</kbd>" unless KEYMAP.key?(name)

      "<kbd class=\"key-#{name}\">#{h KEYMAP[name]}</kbd>"
    end

    def h(value)
      CGI.escapeHTML(value.to_s)
    end

    # Before the site's own styles, so they can override these
    def add_css(doc)
      head = doc.at('head')
      return if head.nil? || head.at("style[data-spaceship='keys']")

      style = doc.create_element('style', css)
      style['data-spaceship'] = 'keys'
      first = head.at('link[rel~="stylesheet"], style')
      first ? first.add_previous_sibling(style) : head.add_child(style)
    end

    def css
      k = ".#{klass}"
      "#{k}{white-space:nowrap}" \
        "#{k} kbd{display:inline-block;padding:.1em .45em;font:.85em/1.4 ui-monospace,SFMono-Regular," \
        'Menlo,Consolas,monospace;color:#1f2328;background:#f6f8fa;border:1px solid #d1d9e0;' \
        'border-radius:6px;box-shadow:inset 0 -1px 0 #d1d9e0;vertical-align:middle}' \
        "#{k}>span{padding:0 .2em}" \
        "#{symbol_css(k, SYMBOLS, 'before', 'padding-right')}" \
        "#{symbol_css(k, SYMBOLS_AFTER, 'after', 'padding-left')}" \
        "@media (prefers-color-scheme:dark){#{k} kbd{color:#f0f6fc;background:#151b23;" \
        'border-color:#3d444d;box-shadow:inset 0 -1px 0 #3d444d}}'
    end

    def symbol_css(k, symbols, pseudo, padding)
      symbols.flat_map do |names, code|
        names.map { |name| "#{k} .key-#{name}::#{pseudo}{content:\"\\#{code}\";#{padding}:.4em}" }
      end.join
    end
  end
end
