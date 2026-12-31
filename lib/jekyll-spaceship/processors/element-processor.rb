# frozen_string_literal: true

module Jekyll::Spaceship
  class ElementProcessor < Processor
    priority :lowest

    # Elements that can't have children
    VOID_ELEMENTS = %w(
      area base br col embed hr img input link meta param source track wbr
    ).freeze

    TAG_NAME = /\A[a-zA-Z][\w:-]*\z/.freeze

    def self.config
      { 'css' => [] }
    end

    # Check the rules once, when the config is loaded: invalid selectors
    # and patterns stop the build, naming the rule; shapes that would do
    # nothing are dropped with a warning. Each rule becomes a mapping of
    # selector lists to values, with patterns compiled.
    def self.normalize_config(config)
      css = config['css']
      if css.is_a?(Hash)
        warn_config 'css must be a list of rules (`- selector: ...`), not a mapping: ignored'
        css = []
      end
      config['css'] = Array(css).each_with_index.map do |rule, index|
        Rule.new(index + 1, rule).normalize
      end.compact.reject(&:empty?)
      config
    end

    def self.warn_config(message)
      Logger.new(class_name).warn message
    end

    # One rule of the `css` list, e.g. { 'a' => { 'props' => ... } }
    class Rule
      def initialize(number, rule)
        @number = number
        @rule = rule
        @label = rule.is_a?(Hash) ? rule.keys.flat_map { |key| Array(key) } : Array(rule)
        @label = "css rule #{number} (#{@label.map { |key| key.to_s.inspect }.join(', ')})"
      end

      def normalize
        return warn('no value, ignored') if @rule.is_a?(String)
        return warn("is not a `selector: value` pair, ignored: #{@rule.inspect}") unless @rule.is_a?(Hash)

        @rule.each_with_object({}) do |(key, value), result|
          selectors = Array(key).map(&:to_s)
          selectors.each { |selector| check_selector(selector) }
          value = normalize_value(value)
          result[selectors] = value unless value.nil?
        end
      end

      private

      def warn(message)
        ElementProcessor.warn_config "#{@label}: #{message}"
        nil
      end

      def error(message)
        raise ProcessorError, "#{ElementProcessor.class_name}: #{@label}: #{message}"
      end

      def check_selector(selector)
        Nokogiri::CSS.xpath_for(selector)
      rescue Nokogiri::CSS::SyntaxError => e
        error "invalid selector #{selector.inspect}: #{e.message}"
      end

      def normalize_value(value)
        case value
        when String then value
        when Hash then normalize_element(value, '', rename: true)
        when nil then warn('no value, ignored')
        else warn("expects html or a mapping, not #{value.inspect}: ignored")
        end
      end

      # A matched element (rename: true) or a created one: name, props,
      # children and, for matched elements, wrap. nil when it is dropped.
      def normalize_element(data, path, rename: false)
        data = data.dup
        name = data['name']
        unless name.nil? || name.to_s.match?(TAG_NAME)
          return warn("#{prefix(path)}invalid tag name #{name.to_s.inspect}, #{rename ? 'rule ignored' : 'ignored'}")
        end

        data['props'] = normalize_props(data['props'], path) if data.key?('props')
        data.delete('props') if data['props'].nil?
        if data.key?('children')
          if VOID_ELEMENTS.include?(name.to_s.downcase) && !data['children'].nil?
            warn "#{prefix(path)}<#{name}> is a void element and can't have children"
          end
          normalize_children(data, path)
        end
        normalize_wrap(data) if rename && data.key?('wrap')
        data
      end

      def prefix(path)
        path.empty? ? '' : "#{path}: "
      end

      def normalize_props(props, path)
        return warn("#{path}#{path.empty? ? '' : '.'}props must be a mapping, ignored") unless props.is_a?(Hash)

        props.each_with_object({}) do |(prop, value), result|
          key = "#{path}#{path.empty? ? '' : '.'}props.#{prop}"
          if value.is_a?(Array)
            if value.size != 2
              warn "#{key}: expects [pattern, replacement], not #{value.inspect}: ignored"
              next
            end
            value = [compile(value[0], key), value[1].to_s]
          end
          result[prop.to_s] = value
        end
      end

      def compile(pattern, key)
        Regexp.new(pattern.to_s)
      rescue RegexpError => e
        error "#{key}: invalid pattern #{pattern.to_s.inspect}: #{e.message}"
      end

      # children: nil empties the element, html replaces its content, and
      # a list of html and mappings is built; one empty item in the list
      # stands for the existing content.
      def normalize_children(data, path)
        children = data['children']
        return if children.nil? || children.is_a?(String)

        list = children.is_a?(Array) ? children : [children]
        list = list.each_with_index.map do |child, i|
          normalize_child(child, "#{path.empty? ? '' : "#{path}."}children[#{i + 1}]")
        end
        list = list.reject { |child| child == :drop }
        if list.count(&:nil?) > 1
          warn "#{prefix(path)}children: only one empty item is used, the first; the others are ignored"
          first = list.index(nil)
          list = list.each_with_index.reject { |item, i| item.nil? && i != first }.map(&:first)
        end
        # nothing left to build: leave the content alone
        return data.delete('children') if list.empty?

        data['children'] = list
      end

      def normalize_child(child, path)
        case child
        when nil, String then child
        when Hash
          return (warn("#{path} has no name, ignored") || :drop) if child['name'].nil?

          normalize_element(child, path) || :drop
        else
          warn("#{path}: expects html or a mapping, not #{child.inspect}: ignored") || :drop
        end
      end

      def normalize_wrap(data)
        wrap = data['wrap']
        return unless wrap.is_a?(Hash)

        data['wrap'] = normalize_element(wrap.reject { |k, _| k == 'children' }, 'wrap')
        data.delete('wrap') if data['wrap'].nil?
      end
    end

    def html_may_apply?(_html)
      !config['css'].empty?
    end

    def on_handle_html_document(doc)
      return if config['css'].size.zero?

      # handle each css pattern
      config['css'].each do |data|
        data.each do |key, val|
          key = [key] if key.kind_of? String
          key.each do |pattern|
            nodes = doc.css(pattern)
            nodes.each do |element|
              handle_css_pattern({
                :doc => doc,
                :element => element,
                :data => val
              })
            end
            self.handled = true unless nodes.empty?
          end
        end
      end
    end

    def handle_css_pattern(data)
      doc = data[:doc]
      element = data[:element]
      data = data[:data]

      if data.kind_of? String
        element.replace Html.fragment_for(element, data)
      elsif data.kind_of? Hash
        handle_hash_element({
          :doc => doc,
          :element => element,
          :data => data,
        })
      end
    end

    # The nodes built from a list of html strings and mappings
    def create_children(data)
      doc = data[:doc]
      data = data[:data]
      root = doc.document.fragment("")

      data = [data] unless data.kind_of? Array
      data.each do |child_data|
        node = self.create_element({
          :doc => doc,
          :data => child_data
        })
        next if node.nil?
        if child_data.kind_of?(Hash) && !child_data['children'].nil?
          node.children = self.create_children({
            :doc => doc,
            :data => child_data['children']
          })
        end
        root.add_child node
      end
      root.children
    end

    def handle_hash_element(data)
      doc = data[:doc]
      element = data[:element]
      data = data[:data]

      # set name
      element.name = data['name'] unless data['name'].nil?

      set_props(element, data['props'])
      handle_children(doc, element, data)
      wrap_element(doc, element, data['wrap']) if data.has_key?('wrap')
    end

    # Props of matched and created elements alike: nil and false remove
    # the attribute, true sets it empty (a boolean attribute), a
    # [pattern, replacement] pair rewrites the current value and a
    # mapping is joined into a style string.
    def set_props(node, props)
      props&.each do |prop, val|
        case val
        when nil, false
          node.remove_attribute(prop)
          next
        when true
          val = ''
        when Array
          val = node[prop].to_s.sub(val[0], val[1])
          val = val.strip if prop == 'class'
        when Hash
          val = val.map { |k, v| "#{k}: #{v}" }.join(';')
        end
        node.set_attribute(prop, val.to_s)
      end
    end

    def handle_children(doc, element, data)
      return unless data.has_key?('children')

      children = data['children']
      return element.inner_html = '' if children.nil?
      return element.inner_html = doc.document.fragment(children) if children.kind_of?(String)

      children = [children] unless children.kind_of?(Array)
      split = children.index(nil)
      if split.nil?
        nodes = create_children({ :doc => doc, :data => children })
        element.children = nodes unless nodes.empty?
        return
      end

      # one empty item stands for the existing content
      before = create_children({ :doc => doc, :data => children[0...split] })
      after = create_children({ :doc => doc, :data => children[(split + 1)..-1] })
      if element.children.empty?
        element.add_child(before)
      else
        element.children.first.add_previous_sibling(before)
      end
      element.add_child(after)
    end

    # Put the element inside a new element, e.g. a table in a scrolling
    # div; the wrapper is given as html or as a hash like children's
    def wrap_element(doc, element, data)
      wrapper = if data.kind_of?(String)
        Html.fragment_for(element, data).element_children.first
      elsif data.kind_of?(Hash)
        self.create_element({ :doc => doc, :data => data })
      end
      if wrapper.nil?
        logger.warn "wrap needs an element, e.g. '<div></div>' or { name: div }: #{data.inspect}"
        return
      end

      element.add_previous_sibling(wrapper)
      wrapper.add_child(element)
    end

    def create_element(data)
      doc = data[:doc]
      data = data[:data]

      return if data.nil?
      return doc.document.fragment(data) if data.kind_of? String
      return if data['name'].nil?

      node = doc.document.create_element(data['name'])
      set_props(node, data['props'])
      node
    end
  end
end
