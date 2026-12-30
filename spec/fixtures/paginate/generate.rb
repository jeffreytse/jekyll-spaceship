# frozen_string_literal: true

# Records what jekyll-paginate and jekyll-paginate-v2 produce for the sites
# in sites.rb, as golden/jekyll-<major>/<site>.json. The golden specs
# assert jekyll-spaceship produces the same.
#
# Regenerate (needs network access to install the gems):
#
#   ruby spec/fixtures/paginate/generate.rb
#
# Each Jekyll version and plugin is installed into its own bundle under
# $TMPDIR/spaceship-paginate-golden, and each site is built there in a
# separate process with only that plugin loaded.

require 'json'
require 'tmpdir'
require 'fileutils'

GOLDEN = File.expand_path('golden', __dir__)
PLUGINS = { 'jekyll-paginate' => '1.1.0', 'jekyll-paginate-v2' => '3.0.0' }.freeze
JEKYLLS = ['~> 4.4', '~> 3.10'].freeze

def build(plugin)
  require 'jekyll'
  require plugin
  require_relative 'sites'

  PaginateGolden.sites.each do |name, site|
    next unless site['plugin'] == plugin

    Dir.mktmpdir('paginate-golden') do |dir|
      PaginateGolden.files(site).each do |path, content|
        file = File.join(dir, path)
        FileUtils.mkdir_p(File.dirname(file))
        File.write(file, content)
      end
      config = PaginateGolden.config(site).merge(
        'source' => dir, 'destination' => File.join(dir, '_site'),
        'quiet' => true, 'plugins' => [plugin]
      )
      built = Jekyll::Site.new(Jekyll.configuration(config))
      PaginateGolden.sorted_entries { built.process }
      dump = {
        'generated_by' => {
          'plugin' => "#{plugin} #{Gem.loaded_specs[plugin].version}",
          'jekyll' => Jekyll::VERSION, 'ruby' => RUBY_VERSION
        }
      }.merge(PaginateGolden.dump(built))
      out = File.join(GOLDEN, "jekyll-#{Jekyll::VERSION.split('.').first}", "#{name}.json")
      FileUtils.mkdir_p(File.dirname(out))
      File.write(out, "#{JSON.pretty_generate(dump)}\n")
      puts "wrote #{out}"
    end
  end
end

def generate
  root = File.join(Dir.tmpdir, 'spaceship-paginate-golden')
  JEKYLLS.product(PLUGINS.to_a).each do |jekyll, (plugin, version)|
    dir = File.join(root, "#{jekyll.delete('~> ')}-#{plugin}")
    FileUtils.mkdir_p(dir)
    File.write(File.join(dir, 'Gemfile'), <<~RUBY)
      source 'https://rubygems.org'
      gem 'jekyll', '#{jekyll}'
      gem '#{plugin}', '#{version}'
      gem 'kramdown-parser-gfm'
      gem 'bigdecimal'
      gem 'csv'
      gem 'base64'
    RUBY
    env = { 'BUNDLE_GEMFILE' => File.join(dir, 'Gemfile'), 'BUNDLE_PATH' => File.join(root, 'bundle') }
    Bundler.with_unbundled_env do
      system(env, 'bundle', 'install', '--quiet', exception: true)
      system(env, 'bundle', 'exec', 'ruby', __FILE__, '--build', plugin, exception: true)
    end
  end
end

if ARGV.first == '--build'
  build(ARGV[1])
else
  require 'bundler'
  generate
end
