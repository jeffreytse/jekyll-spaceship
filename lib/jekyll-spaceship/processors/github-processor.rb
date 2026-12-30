# frozen_string_literal: true

require 'cgi'

module Jekyll::Spaceship
  # Links GitHub references in text as GitHub does: #123 and owner/repo#45
  # to issues (GitHub redirects to pull requests), @user to profiles and
  # commit SHAs (or owner/repo@sha) to commits. Not enabled by default.
  class GithubProcessor < Processor
    def self.config
      {
        # owner/name; defaults to the site's `repository`
        'repository' => nil,
        # e.g. https://github.example.com for GitHub Enterprise
        'base_url' => 'https://github.com',
        'issues' => true,
        'mentions' => true,
        'commits' => true
      }
    end

    # no references in code, links or elements holding no Markdown text
    SKIPPED_TAGS = %w(a code pre kbd samp script style textarea svg math).freeze

    # GitHub user and organization names: alphanumerics and single inner
    # hyphens, at most 39 characters (checked in valid_name?)
    NAME = '[A-Za-z0-9][A-Za-z0-9-]{0,38}'
    REPO = '[\w.-]{1,100}'
    ISSUE = '[1-9]\d{0,9}'
    # lowercase, as git writes them
    SHA = '[0-9a-f]{7,40}'

    # A reference is not part of a longer word, path, email, anchor or
    # colour: it is neither preceded nor followed by a word character
    # (nor by the characters listed for each kind).
    REFERENCE = %r{
      (?<![\w/.@\#&-])(?<owner>#{NAME})/(?<repo>#{REPO})
        (?:\#(?<repo_issue>#{ISSUE})|@(?<repo_sha>#{SHA}))(?![\w-])
      | (?<![\w/&\#])\#(?<issue>#{ISSUE})(?![\w-])
      | (?<![\w/@.`])@(?<user>#{NAME})(?![\w/-]|\.\w)
      | (?<![\w/@\#.-])(?<sha>#{SHA})(?![\w-])
    }x.freeze

    CANDIDATE = /[#@]|[0-9a-f]{7}/.freeze

    def self.normalize_config(config)
      config['base_url'] = config['base_url'].to_s.strip.chomp('/')
      config['base_url'] = 'https://github.com' if config['base_url'].empty?
      config
    end

    def html_may_apply?(html)
      html.match?(CANDIDATE)
    end

    def on_handle_html_document(doc)
      body = Html.body(doc)
      return if body.nil?

      repository = self.repository
      body.xpath('.//text()').each do |node|
        next unless node.content.match?(CANDIDATE)
        next if node.ancestors.any? { |a| SKIPPED_TAGS.include?(a.name) }

        html = link_references(node.content, repository)
        next if html.nil?

        node.replace(Html.fragment_for(node, html))
        self.handled = true
      end
    end

    # The configured repository, else the site's (as jekyll-github-metadata
    # reads it); nil unless it reads owner/name.
    def repository
      value = config['repository']
      value = site_config['repository'] if value.nil? || value.to_s.strip.empty?
      value = value.to_s.strip
      value.match?(%r{\A#{NAME}/#{REPO}\z}o) ? value : nil
    end

    private

    def site_config
      site = page.respond_to?(:site) ? page.site : nil
      (site && site.config) || {}
    end

    # Escaped html with references linked, or nil if there is none.
    def link_references(text, repository)
      html = +''
      last = 0
      pos = 0

      while (match = REFERENCE.match(text, pos))
        link = reference_link(match, repository)
        if link.nil?
          pos = match.begin(0) + 1
          next
        end
        html << h(text[last...match.begin(0)]) << link
        last = pos = match.end(0)
      end

      return nil if last.zero?
      html << h(text[last..-1])
    end

    def reference_link(match, repository)
      if match[:owner]
        return nil unless valid_name?(match[:owner]) && match[:repo].match?(/[^.]/)

        nwo = "#{match[:owner]}/#{match[:repo]}"
        if match[:repo_issue]
          issue_link(nwo, match[:repo_issue], match[0])
        else
          commit_link(nwo, match[:repo_sha], "#{nwo}@#{match[:repo_sha][0, 7]}")
        end
      elsif match[:issue]
        repository && issue_link(repository, match[:issue], match[0])
      elsif match[:user]
        mention_link(match[:user])
      elsif repository && commit_sha?(match[:sha])
        commit_link(repository, match[:sha], match[:sha][0, 7])
      end
    end

    def issue_link(nwo, number, text)
      return nil unless config['issues']

      anchor("#{nwo}/issues/#{number}", text, 'github-reference')
    end

    def commit_link(nwo, sha, text)
      return nil unless config['commits']

      anchor("#{nwo}/commit/#{sha}", text, 'github-reference')
    end

    def mention_link(name)
      return nil unless config['mentions'] && valid_name?(name)

      anchor(name, "@#{name}", 'user-mention')
    end

    def anchor(path, text, css_class)
      "<a class=\"#{css_class}\" href=\"#{h("#{config['base_url']}/#{path}")}\">#{h(text)}</a>"
    end

    def valid_name?(name)
      !name.end_with?('-') && !name.include?('--')
    end

    # A bare SHA needs a digit and a letter, so words written in hex
    # letters (e.g. "deadbeef", "effaced") and plain numbers (dates, phone
    # numbers) are not taken for commits.
    def commit_sha?(sha)
      sha.match?(/\d/) && sha.match?(/[a-f]/)
    end

    def h(value)
      CGI.escapeHTML(value.to_s)
    end
  end
end
