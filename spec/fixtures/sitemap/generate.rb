# frozen_string_literal: true

# Records what jekyll-sitemap writes for the sites in sites.rb, as
# golden/jekyll-<major>/<site>/sitemap.xml and robots.txt. The golden
# spec asserts jekyll-spaceship writes the same.
#
# Regenerate:
#
#   ruby spec/fixtures/sitemap/generate.rb
#
# Each Jekyll version gets its own bundle under
# $TMPDIR/spaceship-sitemap-golden (installed gems are used when present),
# and the sites are built there in a separate process with only
# jekyll-sitemap loaded.

require 'tmpdir'
require 'fileutils'

GOLDEN = File.expand_path('golden', __dir__)
PLUGIN = ['jekyll-sitemap', '1.4.0'].freeze
JEKYLLS = ['~> 4.4', '~> 3.10'].freeze

def build
  require 'jekyll'
  require PLUGIN.first
  require_relative 'sites'
  require_relative '../paginate/sites' # sorted folder reads

  SitemapGolden.sites.each do |name, site|
    Dir.mktmpdir('sitemap-golden') do |dir|
      SitemapGolden.write(site, dir)
      config = SitemapGolden.config(site).merge(
        'source' => dir, 'destination' => File.join(dir, '_site'),
        'quiet' => true, 'plugins' => [PLUGIN.first]
      )
      built = Jekyll::Site.new(Jekyll.configuration(config))
      PaginateGolden.sorted_entries { built.process }
      out = File.join(GOLDEN, "jekyll-#{Jekyll::VERSION.split('.').first}", name)
      FileUtils.mkdir_p(out)
      SitemapGolden.outputs(File.join(dir, '_site')).each do |file, content|
        File.write(File.join(out, file), content) if content
      end
      puts "wrote #{out}"
    end
  end
end

def generate
  root = File.join(Dir.tmpdir, 'spaceship-sitemap-golden')
  JEKYLLS.each do |jekyll|
    dir = File.join(root, jekyll.delete('~> '))
    FileUtils.mkdir_p(dir)
    File.write(File.join(dir, 'Gemfile'), <<~RUBY)
      source 'https://rubygems.org'
      gem 'jekyll', '#{jekyll}'
      gem '#{PLUGIN.first}', '#{PLUGIN.last}'
      gem 'kramdown-parser-gfm'
      gem 'bigdecimal'
      gem 'csv'
      gem 'base64'
    RUBY
    env = { 'BUNDLE_GEMFILE' => File.join(dir, 'Gemfile') }
    Bundler.with_unbundled_env do
      system(env, 'bundle', 'install', '--quiet', '--prefer-local', exception: true)
      system(env, 'bundle', 'exec', 'ruby', __FILE__, '--build', exception: true)
    end
  end
end

if ARGV.first == '--build'
  # before any time is made: Ruby keeps local times it worked out
  ENV['TZ'] = 'UTC'
  build
else
  require 'bundler'
  generate
end
