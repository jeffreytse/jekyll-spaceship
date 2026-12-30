# frozen_string_literal: true

# Records what jekyll-feed writes for the sites in sites.rb, as
# golden/jekyll-<major>/<site>/<every feed file>. The golden spec asserts
# jekyll-spaceship writes the same, apart from the deviations it lists.
#
# Regenerate:
#
#   ruby spec/fixtures/feed/generate.rb
#
# Each Jekyll version gets its own bundle under
# $TMPDIR/spaceship-feed-golden (installed gems are used when present),
# and the sites are built there in a separate process with only
# jekyll-feed loaded.

require 'tmpdir'
require 'fileutils'

GOLDEN = File.expand_path('golden', __dir__)
PLUGIN = ['jekyll-feed', '0.18.0'].freeze
JEKYLLS = ['~> 4.4', '~> 3.10'].freeze

def build
  require 'jekyll'
  require PLUGIN.first
  require_relative 'sites'
  require_relative '../paginate/sites' # sorted folder reads

  FeedGolden.sites.each do |name, site|
    Dir.mktmpdir('feed-golden') do |dir|
      FeedGolden.write(site, dir)
      config = FeedGolden.config(site).merge(
        'source' => dir, 'destination' => File.join(dir, '_site'),
        'quiet' => true, 'plugins' => [PLUGIN.first]
      )
      built = Jekyll::Site.new(Jekyll.configuration(config))
      PaginateGolden.sorted_entries { built.process }
      out = File.join(GOLDEN, "jekyll-#{Jekyll::VERSION.split('.').first}", name)
      FileUtils.rm_rf(out)
      FeedGolden.outputs(File.join(dir, '_site')).each do |file, content|
        path = File.join(out, file)
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, content)
      end
      puts "wrote #{out}"
    end
  end
end

def generate
  root = File.join(Dir.tmpdir, 'spaceship-feed-golden')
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
