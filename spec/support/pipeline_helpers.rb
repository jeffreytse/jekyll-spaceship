# frozen_string_literal: true

# Renders markdown the way a page goes through jekyll-spaceship, without
# building a Jekyll site:
#
#   1. pre_render:  every processor's markdown stage, highest priority first
#   2. kramdown:    Jekyll's markdown converter
#   3. post_render: every processor's html stage, highest priority first,
#                   then <script type="text/markdown"> blocks, then the
#                   final link escaping applied to modified pages
#
# Used by the behaviour specs, which turn README examples into examples.
module PipelineHelpers
  # Minimal stand-ins for the page/site a processor sees during a build:
  # enough for Processor#converter, #ext and #output_ext.
  PipelineSite = Struct.new(:converters, :source)
  PipelinePage = Struct.new(:site, :path, :url_placeholders, :data)

  DEFAULT_LAYOUT = <<~HTML
    <!DOCTYPE html>
    <html>
    <head><title>page</title></head>
    <body>
    {{ content }}
    </body>
    </html>
  HTML

  # Render markdown and return the html string.
  #
  # config: the `jekyll-spaceship` section of _config.yml, e.g.
  #   { 'processors' => [...], 'emoji-processor' => { 'src' => '...' } }
  # layout: nil for a layoutless page (a fragment), :default for a basic
  #   document, or a layout string containing `{{ content }}`.
  def render_page_html(markdown, config: {}, layout: nil)
    processors = pipeline_processors(config)

    content = run_markdown_stage(processors, markdown)
    html = markdown_to_html(content)
    html = apply_layout(html, layout)

    original = html
    processors.each { |processor| html = processor.on_handle_html(html) }
    html = render_markdown_blocks(processors, html)
    html = Jekyll::Spaceship::Processor.escape_html(html) unless html.equal?(original)
    html
  end

  # Render markdown and return the parsed html document.
  def render_page(markdown, config: {}, layout: nil)
    Nokogiri::HTML5(render_page_html(markdown, config: config, layout: layout))
  end

  # Text of a node with whitespace collapsed, for readable assertions.
  def squish(node)
    node.text.gsub(/[[:space:]]+/, ' ').strip
  end

  private

  def pipeline_processors(config)
    names = config['processors'] ||
            Jekyll::Spaceship::Config::DEFAULT_CONFIG['processors']
    names.map do |name|
      klass_name = name.split('-').map(&:capitalize).join
      klass = Jekyll::Spaceship.const_get(klass_name)
      pipeline_processor(klass, config[name] || {})
    end.sort_by { |processor| -processor.priority }
  end

  # Like build_processor, but also supports processors without default
  # config (e.g. TableProcessor, whose #config is nil) and never leaks
  # config between examples: Config.store keeps the merged hash in a
  # global and returns that same object, so mutating #config in place
  # would change the defaults seen by every later processor.
  def pipeline_processor(klass, overrides)
    Jekyll::Spaceship::Config.class_variable_set(:@@store, {})
    processor = klass.new
    processor.instance_variable_set(:@page, pipeline_page)
    unless processor.config.nil?
      config = Jekyll::Spaceship::Config.deep_merge(processor.config, overrides)
      processor.instance_variable_set(:@config, processor.class.prepare_config(config))
    end
    processor
  end

  def pipeline_page
    @pipeline_page ||= begin
      converter = Jekyll::Converters::Markdown.new(Jekyll.configuration('quiet' => true))
      site = PipelineSite.new([converter], '/site')
      PipelinePage.new(site, '/site/page.md', { :output_ext => '.html' }, {})
    end
  end

  def run_markdown_stage(processors, markdown)
    processors.reduce(markdown) do |content, processor|
      next content unless processor.respond_to?(:on_handle_markdown)
      process_markdown(processor, content)
    end
  end

  def apply_layout(html, layout)
    # a block, so backslashes in html are not read as references
    case layout
    when nil then html
    when :default then DEFAULT_LAYOUT.sub('{{ content }}') { html }
    else layout.sub('{{ content }}') { html }
    end
  end

  # Mirrors Manager.dispatch_html_block.
  def render_markdown_blocks(processors, html)
    doc = Jekyll::Spaceship::Html.parse(html)
    blocks = doc.css('script').select do |node|
      Jekyll::Spaceship::Type.html_block_type(node['type'])
    end
    return html if blocks.empty?

    blocks.each do |node|
      content = markdown_to_html(run_markdown_stage(processors, node.content))
      processors.each { |processor| content = processor.on_handle_html(content) }
      node.replace(Jekyll::Spaceship::Html.fragment_for(node, content))
    end
    Jekyll::Spaceship::Html.serialize(doc)
  end
end

RSpec.configure do |config|
  config.include PipelineHelpers, type: :behaviour
  config.define_derived_metadata(file_path: %r{/spec/behaviour/}) do |metadata|
    metadata[:type] ||= :behaviour
  end
end
