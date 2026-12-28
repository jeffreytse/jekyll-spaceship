# frozen_string_literal: true

require 'tmpdir'
require 'fileutils'

# Helpers for integration specs that build a real Jekyll::Site.
module SiteHelpers
  DEFAULT_LAYOUT = <<~HTML
    <!DOCTYPE html>
    <html><head><title>{{ page.title }}</title></head>
    <body>{{ content }}</body></html>
  HTML

  # Write `files` ({ relative path => content }) into a new temporary
  # source directory and build it. Returns a BuiltSite.
  #
  # Jekyll::Spaceship::Manager keeps its processors in class variables and
  # every new Jekyll::Site registers a fresh set of them (see the pending
  # spec in spec/integration/rebuild_spec.rb). Unless `reset: false`, the
  # registered processors are cleared first so builds do not leak into
  # each other.
  def build_site(files, config: {}, reset: true)
    dir = Dir.mktmpdir('spaceship-site')
    files = { '_layouts/default.html' => DEFAULT_LAYOUT }.merge(files)
    files.each do |path, content|
      file = File.join(dir, path)
      FileUtils.mkdir_p(File.dirname(file))
      File.write(file, content)
    end
    reset_spaceship_processors if reset
    site = new_site(dir, config)
    site.process
    BuiltSite.new(site, dir)
  end

  def new_site(dir, config = {})
    Jekyll::Site.new(
      Jekyll.configuration(
        config.merge(
          'source' => dir,
          'destination' => File.join(dir, '_site'),
          'quiet' => true
        )
      )
    )
  end

  def reset_spaceship_processors
    Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, [])
  end

  # A built site and helpers to read its output.
  class BuiltSite
    attr_reader :site, :dir

    def initialize(site, dir)
      @site = site
      @dir = dir
    end

    def output(path)
      File.read(File.join(dir, '_site', path))
    end

    def html(path)
      Nokogiri::HTML5(output(path))
    end

    def cleanup
      FileUtils.remove_entry(dir) if File.directory?(dir)
    end
  end
end
