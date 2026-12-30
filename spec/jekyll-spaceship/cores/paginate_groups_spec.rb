# frozen_string_literal: true

require 'date'
require 'yaml'

# The parts of grouping (issue #192): group keys, date and letter buckets,
# slugs and their collisions, and the group tree.
RSpec.describe 'pagination groups' do
  item_class = Struct.new(:data)
  define_method(:item) { |data| item_class.new(data) }

  define_method(:groups) { Jekyll::Spaceship::Paginate::Groups }

  def level(spec)
    level = groups::Level.new(spec)
    expect(level.errors).to eq([])
    level
  end

  def names(level, data)
    level.keys(item(data)).map(&:last)
  end

  describe Jekyll::Spaceship::Paginate::Groups::Level do
    it 'reads a field name, or a map with on:' do
      expect(level('tags').field).to eq('tags')
      expect(level('on' => 'date', 'by' => 'year').by).to eq('year')
      expect(level(YAML.safe_load('{ on: date }')).field).to eq('date')
    end

    it 'puts an item in a group per value of a list, trimmed, once per value whatever its case' do
      expect(level('tags').keys(item('tags' => ['Ruby', ' ruby ', 'Go', '', nil])))
        .to eq([%w[ruby Ruby], %w[go Go]])
      expect(names(level('section'), 'section' => 'News')).to eq(['News'])
      expect(names(level('year'), 'year' => 2024)).to eq(['2024'])
      expect(names(level('tags'), {})).to eq([])
    end

    it 'folds case and Unicode forms for identity' do
      composed = "Paix\u00E3o"
      decomposed = "Paixa\u0303o"
      expect(level('tags').keys(item('tags' => [composed, decomposed, 'PAIXÃO'])).size).to eq(1)
    end

    it "reads a document's collection as its collection field" do
      doc = Struct.new(:data, :collection).new({}, Struct.new(:label).new('recipes'))
      expect(level('collection').keys(doc)).to eq([%w[recipes recipes]])
    end

    it 'reads category as categories and tag as tags, as where: does' do
      expect(names(level('category'), 'category' => 'x', 'categories' => %w[News Dev])).to eq(%w[News Dev])
      expect(names(level('Tag'), 'tags' => ['Ruby'])).to eq(['Ruby'])
      expect(level('category').field).to eq('category')
    end

    it 'reads nested fields with dots' do
      expect(names(level('author.name'), 'author' => { 'name' => 'Ann' })).to eq(['Ann'])
    end

    it 'buckets dates by year, month or day, skipping values that are not dates' do
      data = { 'date' => Time.new(2024, 5, 3, 10, 0, 0, '+02:00'), 'updated' => ['2023-12-31', 'soon'] }
      expect(names(level('on' => 'date', 'by' => 'year'), data)).to eq(['2024'])
      expect(names(level('on' => 'date', 'by' => 'month'), data)).to eq(['2024-05'])
      expect(names(level('on' => 'date', 'by' => 'day'), data)).to eq(['2024-05-03'])
      expect(names(level('on' => 'updated', 'by' => 'month'), data)).to eq(['2023-12'])
    end

    it 'buckets by first letter, accents removed, others into other:' do
      lv = level('on' => 'title', 'by' => 'letter')
      expect(names(lv, 'title' => 'apple')).to eq(['A'])
      expect(names(lv, 'title' => 'Été')).to eq(['E'])
      expect(names(lv, 'title' => '中文')).to eq(['中'])
      expect(names(lv, 'title' => '42 things')).to eq(['0-9'])
      expect(names(level('on' => 'title', 'by' => 'letter', 'other' => '#'), 'title' => '+1')).to eq(['#'])
    end

    it 'filters group values with where:' do
      expect(level('on' => 'tags', 'where' => %w[ruby go]).keep?('Ruby')).to be(true)
      expect(level('on' => 'tags', 'where' => %w[ruby go]).keep?('Rust')).to be(false)
      expect(level('on' => 'tags', 'where' => { 'none' => ['draft'] }).keep?('Draft')).to be(false)
      expect(level('on' => 'tags', 'where' => '/^r/i').keep?('Rust')).to be(true)
    end

    it 'slugs names readably, keeping Unicode letters, with date paths for dates' do
      lv = level('tags')
      expect(['中文', 'C#', 'machine learning', 'Paixão', 'R&D'].map { |n| lv.slug(n) })
        .to eq(%w[中文 c machine-learning paixão r-d])
      expect(lv.slug('+++')).to eq('+++')
      expect(level('on' => 'date', 'by' => 'month').slug('2024-05')).to eq('2024/05')
      expect(level('on' => 'tags', 'slugify' => 'ascii').slug('Paixão')).to eq('paix-o')
    end

    it 'names bad options and drops the level without a field' do
      expect(groups::Level.new('on' => 'tags', 'by' => 'week', 'colour' => 1).errors)
        .to eq(['unknown group option `colour`', 'by must be year, month, day or letter, not "week"'])
      expect(groups::Level.new(3)).not_to be_valid
      expect(groups::Level.new('by' => 'year')).not_to be_valid
    end
  end

  describe Jekyll::Spaceship::Paginate::Groups::Slugs do
    it 'gives values that slug the same unique slugs, in first-seen order, and names them' do
      slugs, collisions = described_class.assign(['C++', 'Go', 'C#', 'C 2'], &->(name) { Jekyll::Utils.slugify(name) })
      expect(slugs).to eq(%w[c go c-3 c-2])
      expect(collisions).to eq([['c', ['C++', 'C#'], %w[c c-3]]])
    end
  end

  describe 'Groups.split' do
    def post(title, data)
      item({ 'title' => title }.merge(data))
    end

    it 'splits items into groups, sorted by name, with first-seen display names and no empty groups' do
      a = post('a', 'tags' => %w[ruby Go])
      b = post('b', 'tags' => %w[Ruby Écrire])
      c = post('c', 'tags' => [])
      list = groups.split([b, a, c], [level('tags')], found_in: [a, b, c])
      expect(list.map { |g| [g.name, g.slug, g.items.map { |i| i.data['title'] }] })
        .to eq([['Écrire', 'écrire', ['b']], ['Go', 'go', ['a']], ['ruby', 'ruby', %w[b a]]])
      expect(list.map(&:count)).to eq([1, 1, 2])
    end

    it 'sorts date groups newest first, and by count when asked' do
      items = [post('a', 'date' => Date.new(2023, 1, 1)), post('b', 'date' => Date.new(2024, 1, 1)),
               post('c', 'date' => Date.new(2024, 2, 1))]
      expect(groups.split(items, [level('on' => 'date', 'by' => 'year')]).map(&:name)).to eq(%w[2024 2023])
      expect(groups.split(items, [level('on' => 'date', 'by' => 'year', 'sort' => 'count')]).map(&:name))
        .to eq(%w[2023 2024])
    end

    it 'nests levels, each group knowing its parent, level and path' do
      items = [post('a', 'section' => 'Books', 'sub' => 'Fiction'), post('b', 'section' => 'Books', 'sub' => 'Poetry'),
               post('c', 'section' => 'Music')]
      books, music = groups.split(items, [level('section'), level('sub')])
      expect(books.children.map(&:name)).to eq(%w[Fiction Poetry])
      expect(music.children).to eq([])
      fiction = books.children.first
      expect([fiction.level, fiction.parent.name, fiction.path.map(&:slug)]).to eq([2, 'Books', %w[books fiction]])
    end

    it 'fills permalink and title patterns in one pass, every occurrence, as Urls.format does' do
      books = groups.split([post('a', 'section' => 'Top :num', 'sub' => 'Fiction')], [level('section'), level('sub')]).first
      fiction = books.children.first
      expect(groups.format(':name1 / :name (:title) :group-:group', fiction, ':name')).to eq('Top :num / Fiction (:name) fiction-fiction')
      expect(Jekyll::Spaceship::Paginate::Urls.format(':title - page :num', 2, title: groups.format(':name', books)))
        .to eq('Top :num - page 2')
      expect(groups.format(':group0 :group3 :names', fiction)).to eq(':group0 :group3 :names')
    end

    # An item list that counts the items its loops visit
    visits = Class.new(Array) do
      attr_accessor :count

      %i[each select filter filter_map map].each do |name|
        define_method(name) do |&block|
          return super(&block) if block.nil?

          super() do |item|
            self.count = count.to_i + 1
            block.call(item)
          end
        end
      end
    end

    it 'does work linear in items and levels: each item once per level and group, never once per group' do
      posts = (0...2000).map do |n|
        post("p#{n}", 'tags' => ["t#{n % 200}", "t#{(n * 7 + 3) % 200}"], 'date' => Date.new(2000 + (n % 20), 1, 1))
      end
      tags = level('tags')
      year = level('on' => 'date', 'by' => 'year')
      calls = Hash.new(0)
      [tags, year].each do |lvl|
        allow(lvl).to receive(:keys).and_wrap_original { |m, item| calls[lvl] += 1; m.call(item) }
      end
      found = visits.new(posts)

      list = groups.split(posts, [tags, year], found_in: found)

      in_groups = list.sum(&:count)
      expect(list.size).to eq(200)
      expect(list.sum { |group| group.children.sum(&:count) }).to eq(in_groups)
      # once per item at the first level, once per item of each group at the second
      expect(calls[tags]).to eq(posts.size)
      expect(calls[year]).to eq(in_groups)
      # the list of the collection's order is read in one pass or two, not once per group
      expect(found.count).to be <= 2 * posts.size
    end

    it 'leaves the items alone below the last level' do
      posts = (0...50).map { |n| post("p#{n}", 'tags' => ["t#{n % 5}"]) }
      found = visits.new(posts)
      groups.split(posts, [level('tags')], found_in: found)
      expect(found.count).to be <= posts.size
    end

    it 'reports slug collisions among siblings' do
      warnings = []
      list = groups.split([post('a', 'tags' => ['C++', 'C#'])], [level('tags')], warnings: warnings)
      expect(list.to_h { |g| [g.name, g.slug] }).to eq('C#' => 'c-2', 'C++' => 'c')
      expect(warnings).to eq(['C++ and C# have the same slug `c`: they get `c` and `c-2`'])
    end
  end
end
