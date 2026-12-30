# frozen_string_literal: true

source "https://rubygems.org"
gemspec

gem "jekyll", ENV["JEKYLL_VERSION"] if ENV["JEKYLL_VERSION"]

# Jekyll 3.x does not depend on the GFM parser it uses by default
# (Jekyll 4 does), so declare it for the Jekyll 3 test matrix.
gem "kramdown-parser-gfm"

# liquid 4.0.x requires bigdecimal without declaring it; it is no longer a
# default gem since Ruby 3.4, so Bundler would refuse to load it.
gem "bigdecimal"

# Test coverage (see spec/spec_helper.rb).
gem "simplecov", "~> 0.22", require: false

install_if -> { Gem.win_platform? } do
  gem "tzinfo", "~> 1.2"
  gem "tzinfo-data"
end

group :test do
  # specs record jekyll-sitemap's output and check spaceship steps aside
  # while it is loaded (spec/fixtures/sitemap); never required by the plugin
  gem "jekyll-sitemap", "~> 1.4"
  # the same for jekyll-feed (spec/fixtures/feed)
  gem "jekyll-feed", "~> 0.18"
  # the same for jekyll-seo-tag (spec/fixtures/seo)
  gem "jekyll-seo-tag", "~> 2.9"
end
