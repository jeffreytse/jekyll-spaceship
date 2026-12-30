# frozen_string_literal: true

module Jekyll::Spaceship
  class Register
    def self.walk(start, &block)
      Dir.foreach start do |x|
        path = File.join(start, x)
        if x == '.' or x == '..'
          next
        elsif File.directory?(path)
          block.call(path + '/')
          walk path
        else
          block.call(path)
        end
      end
    end

    # "table", "table-processor" and "TableProcessor" all name the
    # TableProcessor: "tableprocessor"
    def self.processor_key(name)
      key = name.to_s.gsub(/-/, '').downcase
      key.match?(/processor$/) ? key : "#{key}processor"
    end

    # Adds the processor of that name; false when there is none
    def self.use(name)
      name = self.processor_key(name)
      found = false

      self.walk(File.join(File.dirname(__FILE__), '/../processors')) do |path|
        filename = File.basename(path, '.rb')
        next if filename.gsub(/-/, '').downcase != name

        Logger.debug "🗂  use #{filename}"
        require path
        constants = Jekyll::Spaceship.constants.select do |c|
          c.downcase.to_s == name
        end

        next if constants.first.nil?
        _class = Jekyll::Spaceship.const_get(constants.first)
        next unless _class.is_a? Class

        Manager.add _class.new
        found = true
      end
      found
    end
  end
end
