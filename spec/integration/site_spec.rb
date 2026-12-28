# frozen_string_literal: true

require 'tmpdir'
require 'fileutils'
require 'jekyll'
require 'jekyll-spaceship'

RSpec.describe 'building a site' do
  include SiteHelpers

  LAYOUT = <<~HTML
    <!DOCTYPE html>
    <html><head><title>t</title></head>
    <body>{{ content }}
    <svg viewBox="0 0 10 10"><foreignObject><p>fo</p></foreignObject></svg>
    <picture><source srcset="a.webp"><img src="a.png" alt="pic"></picture>
    </body></html>
  HTML

  PAGES = {
    'index.md' => "---\nlayout: default\n---\nHi :smile: and $x^2$\n\n| a | b |\n|---|---|\n| 1 | 2 |\n",
    'bare.md' => "---\n---\nBare :tada: page\n",
    'plain.html' => "---\n---\n<p>nothing &amp; to do</p>\n"
  }.freeze

  before(:all) do
    @dir = Dir.mktmpdir('spaceship')
    FileUtils.mkdir_p(File.join(@dir, '_layouts'))
    File.write(File.join(@dir, '_layouts', 'default.html'), LAYOUT)
    PAGES.each { |name, body| File.write(File.join(@dir, name), body) }

    # count html parses during the build
    parses = 0
    html = Jekyll::Spaceship::Html
    original = html.method(:parse)
    html.define_singleton_method(:parse) do |content|
      parses += 1
      original.call(content)
    end

    config = Jekyll.configuration(
      'source' => @dir,
      'destination' => File.join(@dir, '_site'),
      'quiet' => true
    )
    begin
      # processors registered by other builds in this process would run too
      reset_spaceship_processors
      Jekyll::Site.new(config).process
    ensure
      html.define_singleton_method(:parse, original)
    end
    @parses = parses
  end

  after(:all) { FileUtils.remove_entry(@dir) }

  def output(name)
    File.read(File.join(@dir, '_site', name))
  end

  it 'parses each html page at most once' do
    expect(@parses).to be <= PAGES.size
  end

  it 'keeps case-sensitive SVG names and void elements intact' do
    html = output('index.html')
    expect(html).to include('viewBox="0 0 10 10"', '<foreignObject>')
    expect(html).not_to include('</source>')
  end

  it 'does not inject meta tags or legacy doctypes' do
    html = output('index.html')
    expect(html).to start_with('<!DOCTYPE html>')
    expect(html).not_to include('http-equiv')
  end

  it 'still processes documents' do
    html = output('index.html')
    expect(html).to include('class="emoji"', 'MathJax=', '<table>')
  end

  it 'does not wrap pages without layout into a document' do
    html = output('bare.html')
    expect(html).to include('class="emoji"')
    expect(html).not_to match(/<html|<body|DOCTYPE/i)
  end

  it 'leaves pages without anything to process untouched' do
    expect(output('plain.html')).to eq("<p>nothing &amp; to do</p>\n")
  end
end
