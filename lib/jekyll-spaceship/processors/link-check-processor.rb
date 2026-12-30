# frozen_string_literal: true

require 'set'
require 'addressable/uri'

module Jekyll::Spaceship
  # Reports links to pages, files and #anchors the built site doesn't have.
  # Opt-in: add 'link-check-processor' to the jekyll-spaceship processors
  # list. Only links into the site are checked; nothing is requested.
  class LinkCheckProcessor < Processor
    priority :lowest
    # Every page is rendered by then, and processed too in parallel mode
    # (its hook runs first, at a higher priority), while nothing is
    # written yet: `fail: true` stops a broken site from being written.
    register :site, :post_render

    def self.config
      {
        # raise after reporting, so `jekyll build` exits non-zero (for CI)
        'fail' => false,
        # regular expressions; links, as written, matching one are skipped
        'exclude' => [],
        # whether a #fragment must name an element of the target page
        'anchors' => true,
        # whether img, source, video and audio sources are checked too
        'images' => true
      }
    end

    def self.normalize_config(config)
      config['exclude'] = Array(config['exclude']).map { |pattern| Regexp.new(pattern.to_s) }
      config
    end

    LINKS = 'a[href]'
    MEDIA = 'img[src], source[src], video[src], audio[src]'
    # `http://host/path`, `https://...` and protocol-relative `//host/path`
    ABSOLUTE = %r{\A(?:https?:)?//([^/?#]*)(.*)\z}im.freeze
    # any other scheme (mailto:, tel:, data:, javascript:, ...)
    SCHEME = /\A[a-z][a-z\d+\-.]*:/i.freeze

    def process?
      page.is_a?(Jekyll::Site)
    end

    def on_site_post_render(site)
      baseurl = site.baseurl.to_s.chomp('/')
      baseurl = "/#{baseurl}" unless baseurl.empty? || baseurl.start_with?('/')
      host = site_host(site)
      targets, sources = index(site)

      checked = 0
      problems = []
      sources.each do |item, path, links|
        url = "#{baseurl}#{item.url}"
        links.each do |href|
          target = config['exclude'].none? { |re| re.match?(href) } && resolve(href, url, host: host)
          next unless target

          checked += 1
          problem = problem(target, path, baseurl, targets)
          problems << "#{Manager.describe(item)}: #{href} — #{problem}" if problem
        end
      end
      report(problems.uniq, checked, sources.size)
    end

    # Every file of the site by its path under the destination, with the
    # element ids of html pages (nil when unknown, e.g. for a pdf), and
    # the links of each page to check. Each page is parsed once.
    def index(site)
      targets = {}
      sources = []
      site.each_site_file do |item|
        path = item.destination(site.dest).delete_prefix(site.dest)
        path = "/#{path}" unless path.start_with?('/')
        targets[path] = nil
        next unless item.respond_to?(:output) && item.output.is_a?(String)
        next unless Type.html?(Manager.output_ext(item))

        doc = Html.parse(item.output)
        targets[path] = anchors(doc)
        sources << [item, path, links(doc)] if Manager.page_uses?(item, self)
      end
      # files other processors write later, e.g. the search index
      Manager.processors.each do |processor|
        next unless processor.respond_to?(:written_files)

        processor.written_files(site).each { |path| targets[path] = nil unless targets.key?(path) }
      end
      [targets, sources]
    end

    def anchors(doc)
      ids = doc.css('[id]').map { |node| node['id'] }
      Set.new(ids + doc.css('a[name]').map { |node| node['name'] })
    end

    def links(doc)
      selector = config['images'] ? "#{LINKS}, #{MEDIA}" : LINKS
      doc.css(selector).map { |node| (node.name == 'a' ? node['href'] : node['src']).strip }
    end

    # The path (decoded, baseurl included) and fragment a link on the page
    # served at `page_url` points to; the path is nil for the same page.
    # Nil for links that leave the site.
    def resolve(href, page_url, host: nil)
      link, fragment = href.split('#', 2)
      link = link.to_s.split('?', 2).first.to_s
      if (match = ABSOLUTE.match(link))
        return unless host && match[1].sub(/:\d*\z/, '').casecmp?(host)

        link = match[2].empty? ? '/' : match[2]
      elsif SCHEME.match?(link)
        return
      end
      path = expand(link, page_url) unless link.empty?
      [path && decode(path), fragment && decode(fragment)]
    end

    # The path within the site, nil when it is outside the baseurl.
    def unbased(path, baseurl)
      return path if baseurl.empty?
      return '/' if path == baseurl

      path.start_with?("#{baseurl}/") ? path.delete_prefix(baseurl) : nil
    end

    # The file a path is served from, as `jekyll serve` and GitHub Pages
    # serve them: /docs/ and /docs from docs/index.html, /about from
    # about.html.
    def lookup(path, targets)
      candidates = if path.end_with?('/')
                     ["#{path}index.html"]
                   else
                     [path, "#{path}.html", "#{path}/index.html"]
                   end
      candidates.find { |candidate| targets.key?(candidate) }
    end

    private

    def problem(target, page_path, baseurl, targets)
      path, fragment = target
      if path.nil?
        file = page_path
      else
        relative = unbased(path, baseurl)
        return "not under baseurl \"#{baseurl}\"" if relative.nil?

        file = lookup(relative, targets)
        return 'no such page or file' if file.nil?
      end
      return unless config['anchors'] && fragment && !fragment.empty?

      ids = targets[file]
      # browsers scroll to the top for #top without such an element
      return if ids.nil? || ids.include?(fragment) || fragment.casecmp?('top')

      "no element with id \"#{fragment}\""
    end

    def report(problems, checked, pages)
      problems.each { |problem| logger.warn problem }
      if problems.empty?
        logger.info "#{checked} internal links on #{pages} pages checked, none broken"
        return
      end

      summary = "#{problems.size} broken link#{'s' unless problems.size == 1} found"
      logger.warn summary
      raise ProcessorError, "#{name}: #{summary}" if config['fail']
    end

    def site_host(site)
      url = site.config['url'].to_s
      match = ABSOLUTE.match(url)
      match && match[1].sub(/:\d*\z/, '')
    end

    # Resolve . and .. segments against the directory of the page url.
    def expand(link, page_url)
      path = link.start_with?('/') ? link : page_url.sub(%r{[^/]*\z}, '') + link
      parts = []
      segments = path.split('/', -1).drop(1)
      segments.each do |segment|
        case segment
        when '..' then parts.pop
        when '.' then next
        else parts << segment
        end
      end
      # a trailing . or .. names a directory
      parts << '' if %w[. ..].include?(segments.last)
      "/#{parts.join('/')}"
    end

    def decode(text)
      decoded = Addressable::URI.unencode(text).to_s.dup.force_encoding(Encoding::UTF_8)
      decoded.valid_encoding? ? decoded : text
    end
  end
end
