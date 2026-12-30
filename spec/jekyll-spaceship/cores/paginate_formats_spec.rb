# frozen_string_literal: true

require 'date'
require 'json'

# Extra output formats of paginated pages (issue #192): the JSON file of a
# page, its path and its contents.
RSpec.describe Jekyll::Spaceship::Paginate::Formats do
  doc_class = Struct.new(:url, :data)

  it 'puts the JSON file next to the page: index.json in a folder, else the extension replaced' do
    expect(%w[/blog/ /blog/page/2/ /blog/page/2.html /blog/page/2 /tags/c%23/].map { |u| described_class.json_url(u) })
      .to eq(%w[/blog/index.json /blog/page/2/index.json /blog/page/2.json /blog/page/2.json /tags/c%23/index.json])
  end

  it 'serialises an item with the fields asked for, in their order, dates in ISO 8601' do
    doc = doc_class.new('/a/', 'title' => 'A', 'date' => Time.utc(2024, 5, 3, 10, 30),
                               'day' => Date.new(2024, 5, 4), 'tags' => %w[x y], 'author' => { 'name' => 'Ann' })
    expect(described_class.item(doc, %w[url title date excerpt]))
      .to eq('url' => '/a/', 'title' => 'A', 'date' => '2024-05-03T10:30:00+00:00', 'excerpt' => nil)
    expect(described_class.item(doc, %w[day tags author.name]).to_a)
      .to eq([%w[day 2024-05-04], ['tags', %w[x y]], ['author.name', 'Ann']])
  end

  it 'writes the items, the page navigation with JSON links, and group data on grouped pages, as valid JSON' do
    doc = doc_class.new('/a/', 'title' => 'A')
    values = {
      'items' => [doc], 'page' => 2, 'total_pages' => 3, 'total_items' => 5, 'url' => '/tags/ruby/page/2/',
      'previous' => { 'num' => 1, 'url' => '/tags/ruby/' }, 'next' => { 'num' => 3, 'url' => '/tags/ruby/page/3/' },
      'group' => { 'name' => 'Ruby', 'slug' => 'ruby', 'url' => '/tags/ruby/', 'count' => 5, 'level' => 1,
                   'previous' => nil, 'next' => nil, 'first' => nil, 'last' => nil },
      'groups' => []
    }
    json = JSON.parse(described_class.json(values, %w[url title]))
    expect(json.keys).to eq(%w[items pagination group groups])
    expect(json['items']).to eq([{ 'url' => '/a/', 'title' => 'A' }])
    expect(json['pagination']).to eq(
      'page' => 2, 'total_pages' => 3, 'total_items' => 5, 'url' => '/tags/ruby/page/2/',
      'previous' => { 'num' => 1, 'url' => '/tags/ruby/', 'json' => '/tags/ruby/index.json' },
      'next' => { 'num' => 3, 'url' => '/tags/ruby/page/3/', 'json' => '/tags/ruby/page/3/index.json' }
    )
    expect(json['group']['name']).to eq('Ruby')
  end

  it 'writes the groups of an overview page as they are, and no group data elsewhere' do
    values = { 'items' => [{ 'name' => 'Go', 'slug' => 'go', 'url' => '/tags/go/', 'count' => 2 }],
               'page' => 1, 'total_pages' => 1, 'total_items' => 1, 'url' => '/tags/', 'previous' => nil, 'next' => nil,
               'group' => nil, 'groups' => [] }
    json = JSON.parse(described_class.json(values, %w[url]))
    expect(json.keys).to eq(%w[items pagination])
    expect(json['items']).to eq([{ 'name' => 'Go', 'slug' => 'go', 'url' => '/tags/go/', 'count' => 2 }])
  end

  it 'names unknown formats' do
    expect(described_class.parse(%w[html json xml]))
      .to eq([%w[html json], ['formats: unknown format `xml` is ignored']])
    expect(described_class.parse('json')).to eq([%w[html json], []])
  end
end
