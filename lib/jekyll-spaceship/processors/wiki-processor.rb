# frozen_string_literal: true

require 'cgi'
require 'digest'

module Jekyll::Spaceship
  # Wiki links as Obsidian and Foam write them: [[Page Name]],
  # [[Page|label]], [[Page#Heading]], [[#Heading]] and ![[image.png]] link
  # the site's pages, posts, collection documents and static files.
  # Not enabled by default.
  #
  # Links are resolved in the markdown stage, before Kramdown sees them:
  # Kramdown reads the | of [[Page|label]] as a table cell border, the
  # brackets as a link reference, and turns quotes and dashes of a name
  # into typographic ones. Rendered there as inline html, links work in
  # tables and lists, and reach page.content (feeds, excerpts) too. Code
  # that the default exclusions miss (indented and ~~~ code blocks, html
  # elements, attributes and comments) is skipped here.
  class WikiProcessor < Processor
    # before the table processor reads the | of [[Page|label]]
    priority :highest

    def self.config
      {
        'class' => 'wiki-link',
        'missing_class' => 'wiki-link-missing',
        # log a build warning for missing and ambiguous targets
        'warn' => true
      }
    end

    # [[target]], [[target|label]] and ![[...]]; \[[ is left as text.
    # In a table, the pipe can be written \| as in Obsidian.
    LINK = /(?<!\\)(?<bang>!?)\[\[(?<inner>[^\[\]\n]+)\]\]/.freeze
    PIPE = /\\?\|/.freeze

    IMAGE_EXTENSIONS = %w(.apng .avif .bmp .gif .ico .jfif .jpe .jpeg .jpg .png .svg .webp).freeze

    # Markdown the default exclusions (code spans, ``` blocks, math,
    # Liquid) don't hide but which holds no links
    PROTECTED = [
      # ~~~ code blocks
      /^[ \t]{0,3}(~{3,})[^\n]*\n[\s\S]*?(?:^[ \t]{0,3}\1~*[ \t]*$|\z)/,
      /<!--[\s\S]*?-->/,
      /\{::(nomarkdown|comment)\b[^}]*\}[\s\S]*?\{:\/\1?\}/,
      %r{<(pre|code|kbd|samp|script|style|textarea)\b[^>]*>[\s\S]*?</\1\s*>}i,
      # tags, whose attributes are no place for links
      %r{</?[A-Za-z][^<>]*>}
    ].freeze

    LIST_ITEM = /\A( {0,3}(?:[-+*]|\d{1,9}[.)]))( {1,4}|\t|$)/.freeze

    @@index = nil

    def markdown_may_apply?(content)
      content.include?('[[')
    end

    def on_handle_markdown(content)
      skipped = protected_ranges(content)
      content.gsub(LINK) do
        match = Regexp.last_match
        next match[0] if match[:inner].include?('<!JEKYLL@')
        next match[0] if skipped.any? { |range| range.cover?(match.begin(0)) }

        self.handled = true
        render(match[0], match[:bang] == '!', match[:inner])
      end
    end

    # Part of the cache key of a page's markdown stage: its links point to
    # other pages, so a page with links is processed again whenever the
    # site's pages, their titles, paths or urls change.
    def cache_dependency(page, event)
      return unless event.to_s == 'pre_render'
      return unless page.respond_to?(:site) && page.site.is_a?(Jekyll::Site)
      return unless page.content.to_s.include?('[[') && Manager.page_uses?(page, self)

      self.class.index(page.site).digest
    end

    # The index of the site being built, made once per build (after
    # generators added their pages).
    def self.index(site)
      index = @@index
      return index if index&.site.equal?(site)

      @@index = Index.new(site)
    end

    def self.reset_index
      @@index = nil
    end

    # Names compare ignoring case, and -, _ and whitespace alike
    def self.normalize(name)
      name.to_s.unicode_normalize(:nfc).downcase.gsub(/[\s_-]+/, ' ').strip
    rescue ArgumentError
      name.to_s.downcase.gsub(/[\s_-]+/, ' ').strip
    end

    def self.normalize_path(path)
      path.to_s.sub(%r{\A\.?/+}, '').split('/').map { |part| normalize(part) }.reject(&:empty?).join('/')
    end

    # The pages, documents and static files of a site, by the names wiki
    # links use for them, in a fixed order: pages, then the documents of
    # each collection, then static files, each by path.
    class Index
      Entry = Struct.new(:kind, :url, :path, :titles, :names, :paths)

      attr_reader :site, :entries

      def initialize(site)
        @site = site
        @entries = []
        @headings = {}
        site.pages.select { |page| Type.html?(Manager.output_ext(page)) }
            .sort_by { |page| page_path(page) }.each { |page| add_page(page) }
        site.collections.values.select(&:write?).sort_by(&:label).each do |collection|
          collection.docs.select(&:write?).sort_by(&:relative_path).each { |doc| add_document(doc) }
        end
        site.static_files.select { |file| !file.respond_to?(:write?) || file.write? }
            .sort_by(&:relative_path).each { |file| add_static_file(file) }
      end

      def digest
        @digest ||= Digest::SHA256.hexdigest(
          @entries.map { |e| [e.url, *e.titles, '', *e.names, '', *e.paths].join("\0") }.join("\n")
        )
      end

      # The entries a target names, best first: a title match before a
      # file name, pages and documents before static files (static images
      # first for embeds).
      def lookup(target, embed: false)
        path = WikiProcessor.normalize_path(target)
        return [] if path.empty?

        matches = if path.include?('/')
                    @entries.select { |e| e.paths.any? { |p| p == path || p.end_with?("/#{path}") } }
                  else
                    tier = @entries.select { |e| e.titles.include?(path) }
                    tier.empty? ? @entries.select { |e| e.names.include?(path) } : tier
                  end
        matches.each_with_index.sort_by { |e, i| [rank(e, embed), i] }.map(&:first)
      end

      # The url with the baseurl, as Jekyll's relative_url filter makes it
      def url_for(entry)
        baseurl = site.config['baseurl'].to_s.chomp('/')
        baseurl = "/#{baseurl}" unless baseurl.empty? || baseurl.start_with?('/')
        "#{baseurl}#{entry.url}"
      end

      # The id the site's markdown converter gives a heading with this text
      def heading_id(text)
        @headings[text] ||= begin
          converter = site.find_converter_instance(Jekyll::Converters::Markdown)
          id = converter.convert("# #{text}\n")[/<h1[^>]*\sid="([^"]*)"/, 1]
          id ? CGI.unescapeHTML(id) : fallback_id(text)
        rescue StandardError
          fallback_id(text)
        end
      end

      private

      def rank(entry, embed)
        return entry.kind == :static ? 0 : 1 if embed

        entry.kind == :static ? 1 : 0
      end

      # Kramdown's GFM ids, for converters that set none
      def fallback_id(text)
        text.downcase.gsub(/[^\p{Word}\- \t]/, '').tr(" \t", '-')
      end

      def page_path(page)
        path = page.respond_to?(:relative_path) ? page.relative_path : page.path
        path.to_s.sub(%r{\A/+}, '')
      end

      def add_page(page)
        path = page_path(page)
        names = file_names(path)
        # docs/guide/index.md is the guide page
        dir = File.basename(File.dirname(path))
        names << dir if File.basename(path, '.*') == 'index' && dir != '.'
        add(:page, page.url, path, [page.data['title']], names, path_keys(path))
      end

      def add_document(doc)
        path = doc.relative_path.to_s
        names = file_names(path) + [doc.data['slug']]
        # notes/idea.md as well as _notes/idea.md
        inner = doc.cleaned_relative_path.to_s
        add(:document, doc.url, path, [doc.data['title']], names, path_keys(path) + path_keys(inner))
      end

      def add_static_file(file)
        path = file.relative_path.to_s.sub(%r{\A/+}, '')
        add(:static, file.url, path, [], file_names(path), path_keys(path))
      end

      def file_names(path)
        [File.basename(path), File.basename(path, '.*')]
      end

      def path_keys(path)
        [path, path.sub(/\.[^.\/]*\z/, '')]
      end

      def add(kind, url, path, titles, names, paths)
        normalize = ->(list) { list.compact.map { |n| WikiProcessor.normalize(n) }.reject(&:empty?).uniq }
        paths = paths.map { |p| WikiProcessor.normalize_path(p) }.reject(&:empty?).uniq
        @entries << Entry.new(kind, url, path, normalize.call(titles), normalize.call(names), paths)
      end
    end

    private

    def render(source, embed, inner)
      target, label = inner.split(PIPE, 2).map(&:strip)
      label = nil if label&.empty?
      name, heading = target.split('#', 2).map(&:strip)
      heading = nil if heading&.empty?
      index = self.class.index(page.site)

      if embed && IMAGE_EXTENSIONS.include?(File.extname(name).downcase)
        entry = find(index, name, source, embed: true)
        return missing(source, label || name) if entry.nil?

        return image(index.url_for(entry), name, label)
      end

      text = label || [name, heading].reject { |part| part.nil? || part.empty? }.join(' > ')
      if name.empty?
        return heading ? link("##{fragment(index.heading_id(heading))}", text) : source
      end

      entry = find(index, name, source)
      return missing(source, text) if entry.nil?

      href = index.url_for(entry)
      href += "##{fragment(index.heading_id(heading))}" if heading
      link(href, text)
    end

    def find(index, name, source, embed: false)
      matches = index.lookup(name, embed: embed)
      if matches.size > 1
        others = matches.drop(1).map(&:url).join(', ')
        warn "#{source} matches several pages, linking #{matches.first.url} (not #{others})"
      end
      matches.first
    end

    def link(href, text)
      "<a class=\"#{h config['class']}\" href=\"#{h href}\">#{label_html(text)}</a>"
    end

    def image(src, name, label)
      attrs = +"src=\"#{h src}\""
      size = label&.match(/\A(\d+)(?:x(\d+))?\z/)
      alt = size || label.nil? ? File.basename(name, '.*') : label
      attrs << " alt=\"#{label_html(alt)}\""
      attrs << " width=\"#{size[1]}\"" if size
      attrs << " height=\"#{size[2]}\"" if size && size[2]
      "<img #{attrs}>"
    end

    def missing(source, text)
      warn "no page for #{source}"
      "<span class=\"#{h config['missing_class']}\">#{label_html(text)}</span>"
    end

    def warn(message)
      logger.warn "#{Manager.describe(page)}: #{message}" if config['warn']
    end

    # escaped, and with no | left to end a table cell
    def label_html(text)
      h(text).gsub('|', '&#124;')
    end

    # Characters allowed in a URL fragment stay; the rest are
    # percent-encoded as UTF-8
    def fragment(id)
      id.gsub(%r{[^A-Za-z0-9\-._~!$&'()*+,;=:@/?]}) do |char|
        char.bytes.map { |byte| format('%%%02X', byte) }.join
      end
    end

    def h(value)
      CGI.escapeHTML(value.to_s)
    end

    # Character ranges of the content that hold no links
    def protected_ranges(content)
      ranges = PROTECTED.flat_map do |regex|
        content.to_enum(:scan, regex).map { Regexp.last_match.begin(0)...Regexp.last_match.end(0) }
      end
      ranges + indented_code_ranges(content)
    end

    # Indented code blocks as Kramdown reads them: lines indented four
    # columns more than the list item they are in (if any), after a blank
    # line; a line indented less ends them.
    def indented_code_ranges(content)
      ranges = []
      offset = 0
      blank_before = true
      in_code = false
      list_indent = nil
      content.each_line do |line|
        text = line.sub(/\A(?: {0,3}>[ ]?)+/, '').chomp
        indent = text[/\A[ \t]*/].gsub("\t", '    ').size
        base = list_indent || 0
        if text.strip.empty?
          blank_before = true
        elsif (in_code || blank_before) && indent >= base + 4
          in_code = true
          ranges << (offset...(offset + line.size))
          blank_before = false
        else
          in_code = false
          if (item = text.match(LIST_ITEM))
            list_indent = item[1].size + [item[2].gsub("\t", '    ').size, 1].max
          elsif blank_before && list_indent && indent < list_indent
            list_indent = nil
          end
          blank_before = false
        end
        offset += line.size
      end
      ranges
    end
  end

  # pages added or changed since the last build
  Jekyll::Hooks.register(:site, :after_reset) { WikiProcessor.reset_index }
end
