# frozen_string_literal: true

require 'nokogiri'
require_relative 'type'
require_relative 'html'

module Jekyll::Spaceship
  class Manager
    @@_hooks = {}
    @@_processors = []
    @@_document = nil
    @@_page_states = {}.compare_by_identity
    @@_convert_handlers = {}

    # The markdown stage of these runs right before conversion, after
    # Liquid, rather than at Jekyll's pre_render: Markdown that includes
    # and Liquid output add to a page is handled too.
    CONVERT_CONTAINERS = [:pages, :documents, :posts].freeze

    # Per page, per processor state; see Processor#page_state.
    def self.page_state(page, name)
      (@@_page_states[page] ||= {})[name] ||= {}
    end

    @@_kept_states = {}.compare_by_identity

    # A rendered document's state is kept while feed-processor is in use:
    # a feed runs the html stage on its content again (Feed::Content)
    def self.release_page_state(page)
      state = @@_page_states.delete(page)
      return if state.nil? || state.empty? || !page.is_a?(Jekyll::Document) || Feed.processor.nil?

      @@_kept_states[page] = state
    end

    # The state a rendered document had (empty without), once
    def self.kept_page_state(page)
      @@_kept_states.delete(page) || {}
    end

    # Runs the block with the page's state set to state, released after
    def self.with_page_state(page, state)
      @@_page_states[page] = Marshal.load(Marshal.dump(state))
      yield
    ensure
      @@_page_states.delete(page)
    end

    def self.clear_page_states
      @@_page_states.clear
      @@_kept_states.clear
    end

    def self.add(processor)
      # register for listening event
      processor.registers.each do |_register|
        container = _register.first
        events = _register.last.uniq
        events = events.select do |event|
          next true if event.match(/^after/)
          next true if event.match(/^post/)

          next events.index(event.to_s.gsub(/^pre/, 'post').to_sym).nil?
        end
        events.each do |event|
          self.hook container, event
        end
      end
      # a new site (e.g. another Jekyll::Site in the same process) loads its
      # config again: replace the previous instance instead of adding one
      @@_processors.reject! { |p| p.class == processor.class }
      @@_processors.push(processor)
      # higher priority first; the same priority keeps the order processors
      # were added in, as listed in _config.yml (sort alone isn't stable)
      @@_processors = @@_processors.each_with_index
                                   .sort_by { |p, index| [-p.priority, index] }
                                   .map(&:first)
    end

    def self.hook(container, event, &block)
      return if not is_hooked? container, event

      handler = ->(page) {
        self.dispatch page, container, event
        block.call if block
      }

      if event.to_s.start_with?('after')
        Jekyll::Hooks.register container, event do |page|
          handler.call page
        end
      elsif event.to_s.start_with?('post')
        Jekyll::Hooks.register container, event do |page|
          handler.call page
        end
        # auto add pre-event for render; other post events (e.g. post_write,
        # post_read) have no pre counterpart in Jekyll
        if event.to_s.end_with?('render')
          self.hook container, event.to_s.sub('post', 'pre').to_sym
        end
      elsif event == :pre_render && CONVERT_CONTAINERS.include?(container)
        @@_convert_handlers[container] = handler
      elsif event.to_s.start_with?('pre')
        Jekyll::Hooks.register container, event do |page|
          handler.call page
        end
      end
    end

    # Run the markdown stage on a page's content as Liquid left it, and
    # return the content to convert. Jekyll::Renderer#convert calls this.
    def self.before_convert(page, content)
      handlers = convert_containers(page).filter_map { |c| @@_convert_handlers[c] }
      return content if handlers.empty?

      page.content = content
      handlers.each { |handler| handler.call(page) }
      page.content
    end

    # The page's content as converted, before it is placed in its layout,
    # and what page.content holds for feeds and jsonify: processors with
    # handle_converted(page, html) finish there what their markdown stage
    # started. Jekyll::Renderer#convert calls this.
    def self.after_convert(page, output)
      return output if !output.is_a?(String) || convert_containers(page).empty?

      @@_processors.each do |processor|
        next unless processor.respond_to?(:handle_converted)

        output = self.with_context(processor, page) { processor.handle_converted(page, output) }
      end
      output
    end

    # The containers Jekyll triggers pre_render hooks for on this page; an
    # excerpt and other renderables have none
    def self.convert_containers(page)
      if page.is_a?(Jekyll::Document)
        containers = [:documents]
        containers.unshift(:posts) if page.collection&.label == 'posts'
        containers
      elsif page.is_a?(Jekyll::Page)
        [:pages]
      else
        []
      end
    end

    def self.is_hooked?(container, event)
      hook_name = "#{container}_#{event}".to_sym
      return false if @@_hooks.has_key? hook_name

      @@_hooks[hook_name] = true
    end

    # Containers and events whose processing depends only on the page's text
    # (plus config), so its result can be cached between builds.
    CACHED_CONTAINERS = [:pages, :documents, :posts].freeze
    CACHED_EVENTS = { :pre_render => :content, :post_render => :output }.freeze

    # A page's front matter can turn the plugin off or choose its
    # processors:
    #   jekyll-spaceship: false
    #   jekyll-spaceship: { processors: [table-processor, mathjax] }
    def self.page_uses?(page, processor)
      setting = self.page_setting(page)
      return true if setting.nil? || setting == true
      return false unless setting.is_a?(Hash)

      names = setting['processors']
      return true unless names.is_a?(Array)

      names.any? { |name| Register.processor_key(name) == processor.name.downcase }
    end

    def self.page_setting(page)
      return nil if page.is_a?(Jekyll::Site) || !page.respond_to?(:data)

      data = page.data
      data['jekyll-spaceship'] if data.is_a?(Hash)
    end

    def self.dispatch(page, container, event)
      # parallel mode processes the html stage once every page is rendered
      return Parallel.defer(page, container) if Parallel.defer?(page, container, event)

      field = CACHED_EVENTS[event] if CACHED_CONTAINERS.include?(container)
      input = page.public_send(field) if field
      if field && input.is_a?(String) && Cache.enabled?
        self.dispatch_cached(page, container, event, field, input)
      else
        self.run_processors(page, container, event)
      end
      self.after_processors(page)
    ensure
      # the page is rendered: its processor state is no longer needed
      self.release_page_state(page) if field == :output
    end

    def self.dispatch_cached(page, container, event, field, input)
      missed = false
      entry = Cache.fetch(Cache.page_key(page, event, input)) do
        missed = true
        self.run_processors(page, container, event)
        self.cache_entry(page, field)
      end
      self.restore_entry(page, field, entry) unless missed
    end

    def self.cache_entry(page, field)
      {
        'result' => page.public_send(field),
        'handled' => @@_processors.select(&:handled).map { |p| p.class.name },
        # a copy: later stages may change the live state
        'state' => Marshal.load(Marshal.dump(@@_page_states[page] || {}))
      }
    end

    def self.restore_entry(page, field, entry)
      page.public_send("#{field}=", entry['result'].dup)
      @@_page_states[page] = Marshal.load(Marshal.dump(entry['state']))
      @@_processors.each do |processor|
        processor.restore_from_cache(
          page, entry['handled'].include?(processor.class.name)
        )
      end
    end

    # The processors in use, highest priority first
    def self.processors
      @@_processors
    end

    def self.run_processors(page, container, event)
      html = event.to_s.start_with?('post') && Type.html?(output_ext(page))
      original = page.output if html
      # dispatch to each processor
      @@_processors.each do |processor|
        self.with_context(processor, page) do
          processor.dispatch page, container, event
        end
        break unless processor.next?
      end
      if html
        self.dispatch_html_block(page)
        self.flush_document(page)
        # serialize and escape only when the output was modified
        unless page.output.equal?(original)
          page.output = Processor.escape_html page.output
        end
        @@_document = nil
      end
    end

    # Name the processor and the page in errors from processor code.
    def self.with_context(processor, page)
      yield
    rescue ProcessorError
      raise
    rescue StandardError => e
      raise ProcessorError,
            "#{processor.name} failed on #{describe(page)}: #{e.message}",
            e.backtrace
    end

    def self.describe(page)
      return 'the site' if page.is_a?(Jekyll::Site)
      return page.relative_path if page.respond_to?(:relative_path) && page.relative_path

      page.respond_to?(:path) ? page.path.to_s : page.to_s
    end

    def self.after_processors(page)
      # update page excerpt
      @@_processors.each do |processor|
        next unless processor.handled
        next unless page.is_a? Jekyll::Document

        break page.data['excerpt'] = Jekyll::Excerpt.new(page)
      end
      # call on_handled
      @@_processors.each do |processor|
        processor.on_handled if processor.handled
        break unless processor.next?
      end
    end

    # Parsed document of the page output, shared by all processors so the
    # page is parsed only once per render. Re-parsed when the output was
    # replaced by someone else in the meantime.
    def self.document(page)
      entry = @@_document
      unless entry && entry[:page].equal?(page) && entry[:output].equal?(page.output)
        entry = @@_document = {
          :page => page,
          :output => page.output,
          :doc => Html.parse(page.output),
          :dirty => false
        }
      end
      entry[:doc]
    end

    # Whether a processor changed the cached document of the page, so its
    # output is out of date
    def self.document_dirty?(page)
      entry = @@_document
      !!(entry && entry[:page].equal?(page) && entry[:output].equal?(page.output) && entry[:dirty])
    end

    # Mark the cached document as modified.
    def self.touch_document(page)
      entry = @@_document
      return unless entry && entry[:page].equal?(page)

      entry[:dirty] = true
    end

    # Write the cached document back to the page output if it was modified.
    def self.flush_document(page)
      entry = @@_document
      return unless entry && entry[:page].equal?(page) && entry[:dirty]

      page.output = Html.serialize(entry[:doc])
      entry[:output] = page.output
      entry[:dirty] = false
    end

    def self.ext(page)
      return unless page.respond_to? :path
      # generated pages whose path is not their source's (pagination)
      return page.source_ext if page.respond_to? :source_ext

      ext = page.path.match(/\.[^.]+$/)
      ext.to_s.rstrip
    end

    def self.output_ext(page)
      return unless page.respond_to? :url_placeholders

      page.url_placeholders[:output_ext]
    end

    def self.converter(page, name)
      page.site.converters.each do |converter|
        class_name = converter.class.to_s.downcase
        return converter if class_name.end_with?(name.downcase)
      end
    end

    def self.handle_html_block(processor, content, type)
      content = processor.on_handle_html_block content, type
      # dispatch to type handlers
      method = "on_handle_#{type}"
      return content unless processor.respond_to? method

      content = processor.pre_exclude content
      content = processor.send method, content
      processor.post_exclude content
    end

    def self.dispatch_html_block(page)
      # markdown blocks are script elements: don't parse a page without one
      return if !self.document_dirty?(page) && !page.output.to_s.match?(/<script/i)

      doc = self.document(page)
      doc.css('script').each do |node|
        type = Type.html_block_type node['type']
        content = node.content
        next if type.nil?

        # dispatch to on_handle_html_block
        @@_processors.each do |processor|
          next unless processor.process?

          content = self.with_context(processor, page) do
            self.handle_html_block(processor, content, type)
          end
        end

        cvter = self.converter page, type
        content = cvter.convert content unless cvter.nil?

        # dispatch to on_handle_html
        @@_processors.each do |processor|
          next unless processor.process?

          content = self.with_context(processor, page) do
            processor.on_handle_html content
          end
        end
        node.replace Html.fragment_for(node, content)
        self.touch_document(page)
      end
    end
  end

  # A failed render can leave state behind; start each build clean.
  Jekyll::Hooks.register(:site, :after_reset) { Manager.clear_page_states }
end

module Jekyll::Spaceship
  # Hands a page's content to the markdown stage after Liquid has run and
  # before it is converted, and the converted content back to the
  # processors (Manager.after_convert).
  module RendererConvert
    def convert(content)
      Manager.after_convert(document, super(Manager.before_convert(document, content)))
    end
  end
end

Jekyll::Renderer.prepend(Jekyll::Spaceship::RendererConvert)
