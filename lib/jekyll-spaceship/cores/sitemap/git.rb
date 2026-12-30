# frozen_string_literal: true

require 'open3'
require 'time'

module Jekyll::Spaceship
  module Sitemap
    # The last commit date of every file of the site, from one `git log`
    # of the whole history: two git processes per build, however many
    # files. nil outside a git repository, without git, or in a shallow
    # clone, whose history would give every file the clone's last commit
    # (CI checkouts: GitHub Actions' checkout needs `fetch-depth: 0`).
    module Git
      SEPARATOR = "\x1e"

      # { path relative to source => Time }, or nil (why: logged once)
      def self.dates(source, logger)
        state, = run(source, 'rev-parse', '--is-inside-work-tree', '--is-shallow-repository')
        inside, shallow = state.to_s.split("\n")
        unless inside == 'true'
          logger.info 'lastmod: git: the site is not in a git repository, so lastmod: auto is used'
          return nil
        end
        if shallow == 'true'
          logger.info 'lastmod: git: the repository is a shallow clone, so lastmod: auto is used ' \
                      '(fetch the whole history, e.g. fetch-depth: 0 with actions/checkout)'
          return nil
        end
        log, ok = run(source, '-c', 'core.quotePath=false', 'log', '--name-only', '--no-renames', '--relative',
                      "--format=#{SEPARATOR}%cI", '--', '.')
        ok ? parse(log) : nil
      end

      # Newest commit first: a file's first commit is its last change
      def self.parse(log)
        dates = {}
        log.split(SEPARATOR).each do |commit|
          lines = commit.split("\n")
          date = lines.shift
          next if date.nil? || date.empty?

          time = nil
          lines.each do |path|
            next if path.empty? || dates.key?(path)

            dates[path] = (time ||= Time.iso8601(date))
          end
        end
        dates
      end

      # [stripped stdout, success]; [nil, false] without git
      def self.run(dir, *args)
        out, _err, status = Open3.capture3('git', '-C', dir, *args)
        [out.strip, status.success?]
      rescue SystemCallError
        [nil, false]
      end

      private_class_method :run
    end
  end
end
