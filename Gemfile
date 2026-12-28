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

# On Ruby 4, Bundler would otherwise pick google-protobuf 3.x (through
# sass-embedded in Jekyll 4), which no longer compiles there.
gem "google-protobuf", ">= 4.0" if RUBY_VERSION >= "4"

install_if -> { Gem.win_platform? } do
  gem "tzinfo", "~> 1.2"
  gem "tzinfo-data"
end
