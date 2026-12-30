# frozen_string_literal: true

# #161: reporting broken internal links and anchors at build time
RSpec.describe 'link check (link-check-processor)' do
  include SiteHelpers

  # a page, a pretty-permalink page, a static file, an image, a post and a
  # page whose name needs encoding in links
  SITE = {
    'docs/setup.md' => <<~MD,
      ---
      layout: default
      ---
      ## Install

      Back [home](../index.html) or [up](..).
    MD
    'pretty.md' => "---\nlayout: default\npermalink: /pretty/\n---\nPretty.\n",
    'assets/manual.pdf' => 'pdf',
    'assets/logo.png' => 'png',
    '_posts/2024-01-01-hello.md' => "---\nlayout: default\n---\nHello.\n",
    'my page.md' => "---\nlayout: default\n---\n<h2 id=\"café\">Café</h2>\n"
  }.freeze

  VALID = <<~MD
    ---
    layout: default
    ---
    <p id="here">Here.</p>

    - [setup]({{ site.baseurl }}/docs/setup.html)
    - [install]({{ site.baseurl }}/docs/setup.html#install)
    - [without extension]({{ site.baseurl }}/docs/setup)
    - [relative](docs/setup.html#install)
    - [pretty]({{ site.baseurl }}/pretty/)
    - [pretty index]({{ site.baseurl }}/pretty/index.html)
    - [post]({{ site.baseurl }}/2024/01/01/hello.html)
    - [manual]({{ site.baseurl }}/assets/manual.pdf)
    - [encoded]({{ site.baseurl }}/my%20page.html#caf%C3%A9)
    - [same page](#here) and [top](#top) and [empty](#)
    - [home]({{ site.baseurl }}/)
    - [external](https://other.com/missing.html), [mail](mailto:me@example.com),
      [phone](tel:+123), [script](javascript:void(0)), [cdn](//cdn.other.com/x.js)

    ![logo]({{ site.baseurl }}/assets/logo.png)
  MD

  def config(options = '', baseurl: nil, url: nil)
    <<~YML
      #{"baseurl: #{baseurl}" if baseurl}
      #{"url: #{url}" if url}
      jekyll-spaceship:
        cache: false
        processors:
          - link-check-processor
        link-check-processor:
          #{options.gsub("\n", "\n    ")}
    YML
  end

  # warnings of a build of the site with `index` as its home page
  def check(index, yml = config, files: {})
    warnings = logged(:warn) do
      @built = build_site(SITE.merge('index.md' => index, '_config.yml' => yml).merge(files))
    end
    warnings.lines.map(&:chomp).grep(/LinkCheckProcessor/)
  end

  def page(body)
    "---\nlayout: default\n---\n#{body}\n"
  end

  before do
    allow(Jekyll::Cache).to receive(:clear_if_config_changed) if defined?(Jekyll::Cache)
  end

  after { @built&.cleanup }
  after(:all) { Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, []) }

  it 'reports nothing when every link is valid' do
    expect(check(VALID)).to eq([])
  end

  it 'reports nothing for valid links under a baseurl' do
    expect(check(VALID, config(baseurl: '/blog'))).to eq([])
  end

  it 'knows the files processors write after rendering, such as the search index' do
    yml = <<~YML
      jekyll-spaceship:
        cache: false
        processors:
          - link-check-processor
          - search-processor
        search-processor:
          filename: search.json
    YML
    expect(check(page('[index](/search.json)'), yml)).to eq([])
  end

  it 'reports a link to a missing page with the file it is in' do
    expect(check(page('[gone](/missing.html)'))).to include(
      'Jekyll Spaceship: [LinkCheckProcessor] index.md: /missing.html — no such page or file'
    )
  end

  it 'reports an anchor missing on the target page' do
    expect(check(page('[x](/docs/setup.html#nope)'))).to include(
      'Jekyll Spaceship: [LinkCheckProcessor] index.md: /docs/setup.html#nope — no element with id "nope"'
    )
  end

  it 'reports an anchor missing on the same page' do
    warnings = check(page("<p id=\"here\">x</p>\n\n[a](#here) [b](#there)"))
    expect(warnings).to include(a_string_ending_with('index.md: #there — no element with id "there"'))
    expect(warnings.join).not_to include('#here')
  end

  it 'reports broken relative links, resolved against the page url' do
    warnings = check(
      page('[a](docs/nope.html)'),
      files: { 'docs/other.md' => page('[b](setup.html) [c](../nope.html) [d](./gone.html)') }
    )
    expect(warnings).to include(
      a_string_ending_with('index.md: docs/nope.html — no such page or file'),
      a_string_ending_with('docs/other.md: ../nope.html — no such page or file'),
      a_string_ending_with('docs/other.md: ./gone.html — no such page or file')
    )
    expect(warnings.join).not_to include('setup.html —')
  end

  it 'reports links that leave out the baseurl' do
    warnings = check(page('[a](/docs/setup.html) [b](/blog/docs/setup.html)'), config(baseurl: '/blog'))
    expect(warnings).to include(
      a_string_ending_with('index.md: /docs/setup.html — not under baseurl "/blog"')
    )
    expect(warnings.join).not_to include('/blog/docs/setup.html —')
  end

  it 'reports links to missing static files' do
    expect(check(page('[a](/assets/manual.pdf) [b](/assets/none.pdf)'))).to include(
      a_string_ending_with('index.md: /assets/none.pdf — no such page or file')
    ).and(satisfy { |w| w.none? { |line| line.include?('manual.pdf') } })
  end

  it 'reports missing images, unless images: false' do
    body = page('![a](/assets/missing.png) <video src="/v.mp4"></video>')
    expect(check(body)).to include(
      a_string_ending_with('index.md: /assets/missing.png — no such page or file'),
      a_string_ending_with('index.md: /v.mp4 — no such page or file')
    )
    @built.cleanup
    expect(check(body, config('images: false'))).to eq([])
  end

  it 'skips anchors with anchors: false' do
    expect(check(page('[x](/docs/setup.html#nope) [y](/gone.html#z)'), config('anchors: false')))
      .to include(a_string_ending_with('/gone.html#z — no such page or file'))
      .and(satisfy { |w| w.none? { |line| line.include?('#nope') } })
  end

  it 'skips links matching an exclude pattern' do
    body = page('[a](/generated/x.html) [b](/missing.html)')
    warnings = check(body, config("exclude: ['^/generated/']"))
    expect(warnings.join).not_to include('/generated/')
    expect(warnings).to include(a_string_ending_with('/missing.html — no such page or file'))
  end

  it 'checks absolute links to the site url, and only those' do
    body = page('[a](https://example.com/missing.html) [b](https://other.com/missing.html)')
    warnings = check(body, config(url: 'https://example.com'))
    expect(warnings).to include(
      a_string_ending_with('index.md: https://example.com/missing.html — no such page or file')
    )
    expect(warnings.join).not_to include('other.com')
  end

  it 'decodes encoded paths and fragments' do
    warnings = check(page('[a](/my%20page.html#caf%C3%A9) [b](/my%20page.html#th%C3%A9)'))
    expect(warnings).to include(a_string_ending_with('/my%20page.html#th%C3%A9 — no element with id "thé"'))
    expect(warnings.join).not_to include('caf%C3%A9')
  end

  it 'reports each broken link of a page once and counts them' do
    warnings = check(page('[a](/missing.html) [b](/missing.html) [c](#gone)'))
    expect(warnings.grep(%r{/missing\.html — }).size).to eq(1)
    expect(warnings.last).to end_with('2 broken links found')
  end

  it 'checks links in posts and leaves out pages that turn the processor off' do
    warnings = check(
      VALID,
      files: {
        '_posts/2024-01-02-broken.md' => page('[a](/nope.html)'),
        'off.md' => "---\njekyll-spaceship: false\n---\n[a](/nope.html)\n"
      }
    )
    expect(warnings).to include(a_string_ending_with('_posts/2024-01-02-broken.md: /nope.html — no such page or file'))
    expect(warnings.join).not_to include('off.md')
  end

  it 'fails the build with fail: true' do
    files = SITE.merge('index.md' => page('[a](/one.html) [b](/two.html)'), '_config.yml' => config('fail: true'))
    expect { @built = build_site(files) }
      .to raise_error(Jekyll::Spaceship::ProcessorError, /2 broken links found/)
  end

  it 'reports every broken link before failing' do
    messages = []
    allow(Jekyll.logger).to receive(:warn) { |topic, message| messages << "#{topic} #{message}" }
    files = SITE.merge('index.md' => page('[a](/one.html) [b](/two.html)'), '_config.yml' => config('fail: true'))
    expect { @built = build_site(files) }.to raise_error(Jekyll::Spaceship::ProcessorError)
    expect(messages).to include(
      a_string_ending_with('/one.html — no such page or file'),
      a_string_ending_with('/two.html — no such page or file')
    )
  end

  it 'does not fail without broken links when fail: true' do
    expect(check(VALID, config('fail: true'))).to eq([])
  end

  it 'reads the final output of pages processed in parallel' do
    files = {}
    20.times { |i| files["p#{i}.md"] = page("Page #{i} :smile: [next](/p#{i + 1}.html) [x](#gone#{i})") }
    yml = config.sub('cache: false', "cache: false\n  parallel: 2")
                .sub('- link-check-processor', "- emoji-processor\n    - link-check-processor")
    allow(Process).to receive(:fork).and_call_original
    warnings = check(VALID, yml, files: files)
    expect(Process).to have_received(:fork).twice
    expect(warnings).to include(a_string_ending_with('p19.md: /p20.html — no such page or file'))
    expect(warnings.grep(/no such page/).size).to eq(1)
    expect(warnings.grep(/no element with id "gone\d+"/).size).to eq(20)
  end
end
