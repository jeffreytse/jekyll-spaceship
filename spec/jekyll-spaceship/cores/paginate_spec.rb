# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::Paginate do
  describe Jekyll::Spaceship::Paginate::Sorter do
    def doc(data)
      instance_double(Jekyll::Document, data: data)
    end

    describe '.compare_strings' do
      it 'orders numbers inside strings naturally' do
        list = ['Post 10', 'Post 9', 'post 1']
        expect(list.sort { |a, b| described_class.compare_strings(a, b) }).to eq(['post 1', 'Post 9', 'Post 10'])
      end

      it 'orders accented letters with their base letter' do
        list = %w[zebra Été eagle apple]
        expect(list.sort { |a, b| described_class.compare_strings(a, b) }).to eq(%w[apple eagle Été zebra])
      end

      it 'orders a prefix first' do
        expect(described_class.compare_strings('Post', 'Post 2')).to eq(-1)
        expect(described_class.compare_strings('Post 2', 'Post')).to eq(1)
      end

      it 'ignores case' do
        expect(described_class.compare_strings('bread', 'Cake')).to eq(-1)
      end
    end

    describe '.value' do
      it 'finds a field whatever the case of its name' do
        expect(described_class.value(doc('Weight' => 3), 'weight')).to eq(3)
        expect(described_class.value(doc('weight' => 3), 'WEIGHT')).to eq(3)
      end

      it 'reads nested fields with : or .' do
        item = doc('meta' => { 'Rank' => 2 })
        expect(described_class.value(item, 'meta:rank')).to eq(2)
        expect(described_class.value(item, 'meta.rank')).to eq(2)
      end

      it 'is nil for a missing field or a hash' do
        expect(described_class.value(doc('a' => 1), 'b')).to be_nil
        expect(described_class.value(doc('a' => { 'b' => 1 }), 'a')).to be_nil
      end
    end

    describe '.sort' do
      let(:items) do
        [doc('title' => 'b', 'n' => 2), doc('title' => 'a', 'n' => nil), doc('title' => 'c', 'n' => 1)]
      end

      it 'sorts ascending with missing values first' do
        expect(described_class.sort(items, 'n', false).map { |d| d.data['title'] }).to eq(%w[a c b])
      end

      it 'reverses the whole order' do
        expect(described_class.sort(items, 'n', true).map { |d| d.data['title'] }).to eq(%w[b c a])
      end

      it 'keeps equal items in their given order, reversed with the rest' do
        same = [doc('id' => 1, 'k' => 1), doc('id' => 2, 'k' => 1), doc('id' => 3, 'k' => 0)]
        expect(described_class.sort(same, 'k', false).map { |d| d.data['id'] }).to eq([3, 1, 2])
        expect(described_class.sort(same, 'k', true).map { |d| d.data['id'] }).to eq([2, 1, 3])
      end

      it 'normalizes each string once, not on every comparison' do
        words = (1..60).map { |n| doc('t' => "Élan #{(n * 37) % 60}") }
        allow(described_class).to receive(:chunks).and_call_original
        described_class.sort(words, 't', false)
        expect(described_class).to have_received(:chunks).exactly(60).times
      end

      it "sorts by a field named none like any other (no sort_field: none, as jekyll-paginate-v2)" do
        list = [doc('none' => 2, 'id' => 'a'), doc('none' => 1, 'id' => 'b')]
        expect(described_class.sort(list, 'none', false).map { |d| d.data['id'] }).to eq(%w[b a])
      end

      it 'compares mixed values without raising' do
        mixed = [doc('v' => 'x'), doc('v' => 2), doc('v' => Date.new(2024, 1, 1))]
        expect { described_class.sort(mixed, 'v', false) }.not_to raise_error
      end
    end
  end

  # jekyll-paginate-v2's category, tag and locale options, translated to
  # where: conditions
  describe 'Legacy.where' do
    def doc(data)
      instance_double(Jekyll::Document, data: data)
    end

    def matching(list, options)
      where = Jekyll::Spaceship::Paginate::Where.new(Jekyll::Spaceship::Paginate::Legacy.where(options))
      expect(where.errors).to eq([])
      list.select { |item| where.match?(item) }
    end

    let(:docs) do
      [
        doc('title' => 'a', 'categories' => %w[News Tech], 'tags' => %w[ruby], 'author' => 'ann',
            'date' => Time.utc(2023, 5, 1)),
        doc('title' => 'b', 'categories' => %w[news], 'tags' => 'go, ruby', 'author' => %w[bob ann],
            'date' => Time.utc(2024, 1, 1)),
        doc('title' => 'c', 'categories' => [], 'tags' => nil, 'author' => 'cat', 'date' => Time.utc(2024, 6, 1)),
        doc('title' => 'd', 'categories' => [2024], 'tags' => [nil], 'date' => nil)
      ]
    end

    def titles(options)
      matching(docs, options).map { |d| d.data['title'] }
    end

    it 'keeps everything without filters' do
      expect(titles({})).to eq(%w[a b c d])
    end

    it 'needs all listed categories (category, as jekyll-paginate-v2)' do
      expect(titles('category' => 'news')).to eq(%w[a b])
      expect(titles('category' => 'news, tech')).to eq(%w[a])
      expect(titles('category' => %w[news tech])).to eq(%w[a])
    end

    it 'treats the category posts as every item' do
      expect(titles('category' => 'posts')).to eq(%w[a b c d])
    end

    it 'splits tags given as a string' do
      expect(titles('tag' => 'go')).to eq(%w[b])
    end

    it "ignores the options jekyll-paginate-v2 doesn't have" do
      expect(titles('tag_any' => 'go', 'where' => { 'author' => 'cat' }, 'year' => 2024, 'date_from' => '2024-01-01'))
        .to eq(%w[a b c d])
    end

    it 'matches locale like a category' do
      list = [doc('locale' => 'en'), doc('locale' => 'fr')]
      expect(matching(list, 'locale' => 'fr')).to eq([list.last])
    end

    it 'matches whole values in any case, special characters included' do
      list = [doc('tags' => ['C++', 'machine learning']), doc('tags' => ['C', 'machine']), doc('locale' => 'en fr')]
      expect(matching(list, 'tag' => 'c++')).to eq([list[0]])
      expect(matching(list, 'tag' => 'Machine')).to eq([list[1]])
      expect(matching(list, 'locale' => 'FR')).to eq([list[2]])
    end
  end

  describe Jekyll::Spaceship::Paginate::Trail do
    def nums(page, total, before, after)
      described_class.window(page, total, before, after).to_a
    end

    it 'centres the window on the current page' do
      expect(nums(5, 9, 2, 2)).to eq([3, 4, 5, 6, 7])
    end

    it 'shifts the window at the edges, keeping its size' do
      expect(nums(1, 9, 2, 2)).to eq([1, 2, 3, 4, 5])
      expect(nums(9, 9, 2, 2)).to eq([5, 6, 7, 8, 9])
    end

    it 'is cut to the pages there are' do
      expect(nums(2, 3, 5, 5)).to eq([1, 2, 3])
    end
  end

  describe '.split' do
    it 'cuts items into pages and keeps an empty first page' do
      expect(described_class.split([1, 2, 3, 4, 5], [2], 0)).to eq([[1, 2], [3, 4], [5]])
      expect(described_class.split([], [2], 0)).to eq([[]])
    end

    it 'limits the number of pages (limit, as jekyll-paginate-v2)' do
      expect(described_class.split([1, 2, 3, 4, 5], [2], 2)).to eq([[1, 2], [3, 4]])
    end
  end

  describe Jekyll::Spaceship::Paginate::Pager do
    it 'gives the fields in the order of the plugin the config is from' do
      v1 = described_class.new(:v1, 'page' => 1, 'posts' => [], 'page_trail' => nil)
      expect(v1.to_liquid.keys.first(3)).to eq(%w[page per_page posts])
      v2 = described_class.new(:v2, 'page' => 1)
      expect(v2.to_liquid.keys.first(3)).to eq(%w[per_page posts total_posts])
    end
  end

  describe Jekyll::Spaceship::Paginate::Urls do
    def template(url:, dir: url, permalink: nil)
      instance_double(Jekyll::Page, url: url, dir: dir, data: { 'permalink' => permalink }.compact)
    end

    describe 'jekyll-paginate-v2 rules' do
      it 'nests later pages under the page folder' do
        urls = described_class::V2.new(template(url: '/blog/'), 'permalink' => '/page:num/')
        expect([urls.page_url(1), urls.page_url(2)]).to eq(['/blog/index.html', '/blog/page2/index.html'])
        expect([urls.link(1), urls.link(2)]).to eq(['/blog/', '/blog/page2/'])
      end

      it 'puts index pages with a custom name and extension in the links' do
        urls = described_class::V2.new(
          template(url: '/r/'), 'permalink' => '/archive/:num/', 'indexpage' => 'list', 'extension' => 'htm'
        )
        expect([urls.link(1), urls.link(2), urls.page_url(2)])
          .to eq(['/r/list.htm', '/r/archive/2/list.htm', '/r/archive/2/list.htm'])
      end

      it 'uses the page permalink as the base' do
        urls = described_class::V2.new(template(url: '/x/', permalink: '/news'), 'permalink' => '/p/:num')
        expect([urls.link(1), urls.link(2)]).to eq(['/news/', '/news/p/2'])
      end

      it 'fills in :max' do
        urls = described_class::V2.new(template(url: '/'), { 'permalink' => '/:num-of-:max/' }, 3)
        expect(urls.link(2)).to eq('/2-of-3/')
      end
    end

    describe '.format' do
      it 'fills in every :num, :max and :title in one pass' do
        expect(described_class.format(':num/:num-:max', 2, 3)).to eq('2/2-3')
        expect(described_class.format(':title - page :num', 2, 3, title: 'Season :num')).to eq('Season :num - page 2')
        expect(described_class.format(':title (:num of :max)', 2, 3, title: 'Top :max')).to eq('Top :max (2 of 3)')
      end

      it 'leaves :max and :title as written without their values' do
        expect(described_class.format('/page:num/:max/:title', 4)).to eq('/page4/:max/:title')
      end
    end

    describe 'jekyll-paginate rules' do
      it 'uses paginate_path from the site root and the page URL first' do
        urls = described_class::V1.new(template(url: '/blog/'), '/blog/page:num')
        expect([urls.link(1), urls.link(2), urls.page_dir(2)]).to eq(['/blog/', '/blog/page2', '/blog/page2'])
      end
    end

    describe 'canonical_urls' do
      it 'keeps the page URL first and nests later pages under it' do
        urls = described_class::Canonical.new(template(url: '/blog.html', dir: '/'), 'permalink' => '/page:num/')
        expect([urls.link(1), urls.link(2), urls.page_url(2)]).to eq(['/blog.html', '/blog/page2/', '/blog/page2/'])
      end
    end
  end

  describe '.logger' do
    it "warns under the processor's name, through one logger" do
      expect(described_class.logger).to be(described_class.logger)
      expect(Jekyll.logger).to receive(:warn).with('Jekyll Spaceship:', '[PaginateProcessor] careful')
      described_class.logger.warn('careful')
    end
  end
end
