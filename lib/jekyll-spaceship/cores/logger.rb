# frozen_string_literal: true

require 'jekyll-spaceship/version'

module Jekyll::Spaceship
  # Writes through Jekyll's logger, so `--quiet` and `--verbose` apply:
  # progress for each page is debug output, problems are warnings.
  class Logger
    TOPIC = 'Jekyll Spaceship:'

    def initialize(namespace = nil)
      @namespace = namespace
    end

    # Shown once per process, when the first site is set up and Jekyll has
    # applied `--quiet`, rather than when the plugin is required.
    def self.display_info
      return if @displayed

      @displayed = true
      info "🚀 Jekyll-Spaceship #{Jekyll::Spaceship::VERSION}"
      info '🎉 A Jekyll plugin to provide powerful supports.'
      info '👉 https://github.com/jeffreytse/jekyll-spaceship'
    end

    def self.info(content)
      Jekyll.logger.info TOPIC, content
    end
    singleton_class.send(:alias_method, :log, :info)

    def self.debug(content)
      Jekyll.logger.debug TOPIC, content
    end

    def self.warn(content)
      Jekyll.logger.warn TOPIC, content
    end

    # True the first time it is asked about a key, e.g. [:topic, site.object_id,
    # site.time] for once per build. Keeps the last keys only.
    def self.once?(key)
      @once ||= []
      return false if @once.include?(key)

      @once.shift if @once.size >= 64
      @once << key
      true
    end

    def info(content)
      self.class.info prefixed(content)
    end
    alias_method :log, :info

    def debug(content)
      self.class.debug prefixed(content)
    end

    def warn(content)
      self.class.warn prefixed(content)
    end

    private

    def prefixed(content)
      @namespace.nil? ? content.to_s : "[#{@namespace}] #{content}"
    end
  end
end
