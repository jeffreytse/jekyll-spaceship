# frozen_string_literal: true

# Records what jekyll-seo-tag writes for the sites in sites.rb, as
# golden/jekyll-<major>/<site>/<every HTML page>. The golden spec asserts
# jekyll-spaceship writes the same tags, apart from the deviations it
# lists.
#
# Regenerate:
#
#   ruby spec/fixtures/seo/generate.rb
#
# Each Jekyll version gets its own bundle under
# $TMPDIR/spaceship-seo-golden (installed gems are used when present),
# and the sites are built there in a separate process with only
# jekyll-seo-tag and jekyll-paginate (for the paginator) loaded.

require 'tmpdir'
require 'fileutils'

GOLDEN = File.expand_path('golden', __dir__)
PLUGINS = [['jekyll-seo-tag', '2.9.1'], ['jekyll-paginate', '1.1.0']].freeze
JEKYLLS = ['~> 4.4', '~> 3.10'].freeze

def build
  require 'jekyll'
  PLUGINS.each { |name, _| require name }
  require_relative 'sites'
  require_relative '../paginate/sites' # sorted folder reads

  SeoGolden.sites.each do |name, site|
    Dir.mktmpdir('seo-golden') do |dir|
      SeoGolden.write(site, dir)
      config = SeoGolden.config(site).merge(
        'source' => dir, 'destination' => File.join(dir, '_site'),
        'quiet' => true, 'plugins' => PLUGINS.map(&:first)
      )
      built = Jekyll::Site.new(Jekyll.configuration(config))
      PaginateGolden.sorted_entries { built.process }
      out = File.join(GOLDEN, "jekyll-#{Jekyll::VERSION.split('.').first}", name)
      FileUtils.rm_rf(out)
      SeoGolden.outputs(File.join(dir, '_site')).each do |file, content|
        path = File.join(out, file)
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, content)
      end
      puts "wrote #{out}"
    end
  end
end

def generate
  root = File.join(Dir.tmpdir, 'spaceship-seo-golden')
  JEKYLLS.each do |jekyll|
    dir = File.join(root, jekyll.delete('~> '))
    FileUtils.mkdir_p(dir)
    File.write(File.join(dir, 'Gemfile'), <<~RUBY)
      source 'https://rubygems.org'
      gem 'jekyll', '#{jekyll}'
      #{PLUGINS.map { |plugin, version| "gem '#{plugin}', '#{version}'" }.join("\n")}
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
