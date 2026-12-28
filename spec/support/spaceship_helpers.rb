# frozen_string_literal: true

# Helpers for exercising processors without building a whole site.
module SpaceshipHelpers
  # Instantiate a processor and merge `config` over its defaults, the same
  # way a `jekyll-spaceship.<processor>` section in _config.yml would.
  #
  # The processor gets its own config hash: the one held by the shared
  # Config store is never mutated, so settings cannot leak into other
  # examples.
  def build_processor(klass, config = {})
    processor = klass.new
    defaults = Marshal.load(Marshal.dump(klass.config || {}))
    merged = Jekyll::Spaceship::Config.deep_merge(defaults, config)
    processor.instance_variable_set(:@config, klass.prepare_config(merged))
    processor
  end

  # Wrap body (and optional head) html into a full document.
  def html_page(body, head: '')
    '<!DOCTYPE html><html><head><title>t</title>' \
      "#{head}</head><body>#{body}</body></html>"
  end

  # Parse html for assertions.
  def parse_html(html)
    Nokogiri::HTML5(html)
  end

  # Run the markdown (pre_render) stage of a processor, including the
  # exclusion of code, math and liquid it applies before handling.
  def process_markdown(processor, markdown)
    content = processor.pre_exclude(markdown)
    content = processor.on_handle_markdown(content)
    processor.post_exclude(content)
  end

  # Run the html (post_render) stage of a processor on a whole document
  # and return the parsed result.
  def process_html(processor, body, head: '')
    parse_html(processor.on_handle_html(html_page(body, head: head)))
  end

  # Convert markdown to html with Jekyll's own kramdown converter.
  def markdown_to_html(markdown)
    @markdown_converter ||= Jekyll::Converters::Markdown.new(
      Jekyll.configuration('quiet' => true)
    )
    @markdown_converter.convert(markdown)
  end

  # Full pipeline for markdown based features (e.g. tables): processor
  # markdown stage, kramdown, then the processor html stage.
  def render_markdown(processor, markdown)
    html = markdown_to_html(process_markdown(processor, markdown))
    process_html(processor, html)
  end
end

RSpec.configure do |config|
  # Site builds load their _config.yml into the class level Config store,
  # which processors created later merge over their defaults. Start every
  # example from an empty store so results do not depend on test order.
  config.before do
    Jekyll::Spaceship::Config.class_variable_set(:@@store, {})
    Jekyll::Spaceship::Manager.clear_page_states
  end
end
