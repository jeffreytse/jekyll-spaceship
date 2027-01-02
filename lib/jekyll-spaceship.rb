# frozen_string_literal: true

require 'jekyll-spaceship/cores/logger'
require 'jekyll-spaceship/cores/cache'
require 'jekyll-spaceship/cores/config'
require 'jekyll-spaceship/cores/manager'
require 'jekyll-spaceship/cores/parallel'
require 'jekyll-spaceship/cores/processor'
require 'jekyll-spaceship/cores/markdown_text'
require 'jekyll-spaceship/cores/math_spans'
require 'jekyll-spaceship/cores/diagram_files'
require 'jekyll-spaceship/cores/diagram_scanner'
require 'jekyll-spaceship/cores/paginate'
require 'jekyll-spaceship/cores/sitemap'
require 'jekyll-spaceship/cores/feed'
require 'jekyll-spaceship/cores/seo'
require 'jekyll-spaceship/cores/artwork'
require 'jekyll-spaceship/cores/register'

module Jekyll::Spaceship
  Config.load_config
end
