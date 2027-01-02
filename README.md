<div align="center">
  <a href="https://github.com/jeffreytse/jekyll-spaceship">
    <img alt="spaceship →~ jekyll" src=".github/assets/logo.svg" width="400">
  </a>
  <p> 🪐 A minimalistic, powerful and extremely customizable Jekyll plugin. </p>

  <br> <h1>🚀 Jekyll Spaceship 🚀</h1>

</div>



<h4 align="center">
  <a href="https://jekyllrb.com" target="_blank"><code>Jekyll</code></a> plugin for Astronauts.
</h4>

<p align="center">

  <a href="https://github.com/sponsors/jeffreytse">
    <img src="https://img.shields.io/static/v1?label=sponsor&message=%E2%9D%A4&logo=GitHub&link=&color=greygreen"
      alt="Donate (GitHub Sponsor)" />
  </a>

  <a href="https://rubygems.org/gems/jekyll-spaceship">
    <img src="https://img.shields.io/gem/v/jekyll-spaceship?color=brightgreen"
      alt="Gem Version" />
  </a>

  <a href="https://github.com/jeffreytse/jekyll-spaceship/actions/workflows/test.yml?query=branch%3Adevelop">
    <img src="https://img.shields.io/github/actions/workflow/status/jeffreytse/jekyll-spaceship/test.yml?branch=develop&label=tests"
      alt="Tests" />
  </a>

  <a href="https://github.com/jeffreytse/jekyll-spaceship/actions/workflows/test.yml?query=branch%3Adevelop">
    <img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fjeffreytse%2Fjekyll-spaceship%2Fbadges%2Fdevelop%2Fcoverage.json"
      alt="Test Coverage" />
  </a>

  <a href="#-requirements">
    <img src="https://img.shields.io/badge/jekyll-%E2%89%A5%203.6-brightgreen?logo=jekyll&logoColor=white"
      alt="Jekyll 3.6 or later" />
  </a>

  <a href="https://github.com/jeffreytse/jekyll-spaceship/blob/master/LICENSE.txt">
    <img src="https://img.shields.io/badge/License-MIT-brightgreen.svg"
      alt="License: MIT" />
  </a>

  <a href="https://rubygems.org/gems/jekyll-spaceship">
    <img src="https://img.shields.io/gem/dt/jekyll-spaceship?color=brightgreen"
      alt="Downloads" />
  </a>

  <a href="#-why-spaceship">
    <img src="https://img.shields.io/badge/made%20for-jekyllers-brightgreen?logo=jekyll&logoColor=white"
      alt="Made for Jekyllers" />
  </a>

  <a href="https://liberapay.com/jeffreytse">
    <img src="http://img.shields.io/liberapay/goal/jeffreytse.svg?logo=liberapay"
      alt="Donate (Liberapay)" />
  </a>

  <a href="https://patreon.com/jeffreytse">
    <img src="https://img.shields.io/badge/support-patreon-F96854.svg?style=flat-square"
      alt="Donate (Patreon)" />
  </a>

  <a href="https://ko-fi.com/jeffreytse">
    <img height="20" src="https://ko-fi.com/img/githubbutton_sm.svg"
      alt="Donate (Ko-fi)" />
  </a>

</p>

<div align="center">
  <h4>
    <a href="https://jekyll-spaceship.jeffreytse.net">Website</a> |
    <a href="#-features">Features</a> |
    <a href="#%EF%B8%8F-installation">Install</a> |
    <a href="#%EF%B8%8F-configuration">Config</a> |
    <a href="#-usage">Usage</a> |
    <a href="#-credits">Credits</a> |
    <a href="#-license">License</a>
  </h4>
</div>

<div align="center">
  <sub>Built with ❤︎ by
  <a href="https://jeffreytse.net">jeffreytse</a> and
  <a href="https://github.com/jeffreytse/jekyll-spaceship/graphs/contributors">contributors </a>
</div>
<br>

> 🧙 **Check out my new project — [Grimoire](https://github.com/jeffreytse/grimoire)**:
> a free, open-source package manager for best practices — 1000+ skills across 26
> domains (engineering, law, finance, design, health, and more), each sourced from a
> real institution or study. Install once, and your AI routes to the right skill
> automatically. ⭐ Star it if you find it useful!

<img alt="Jekyll Spaceship Demo" src="https://user-images.githubusercontent.com/9413601/82250463-15451780-997e-11ea-8809-f411586d9508.gif" />

## 🤔 Why Spaceship?
<!-- #region why-spaceship -->

Jekyll turns Markdown into HTML, but plain Markdown stops short of what
many pages need: tables can't span cells, there is no math or diagram
syntax, a YouTube link stays a link, and much of what GitHub or MkDocs
renders — alerts, tabs, issue references, key combinations — comes out as
plain text.

Spaceship fills these gaps in one plugin, with the syntax you already know
from those tools. Every part is a processor you can turn on or off, per
site or per page, and none of them needs JavaScript at build time — like a
real spaceship, everything you need is on board, without unnecessary
complications.

**💡 Tip:** I hope you enjoy using this plugin. If you like this project,
**a little star** for it is your way make a clear statement: **My work is
valued**. I would appreciate your support! _Thank you!_

<!-- #endregion why-spaceship -->

## ✨ Features
<!-- #region features -->

- 📊 [Tables](#1-table-usage) with colspan, rowspan, multiline and headerless rows, cell alignment and Markdown in cells.
- 🧮 [MathJax](#2-mathjax-usage) for LaTeX math, loaded only on pages that use it.
- 🌱 [PlantUML](#3-plantuml-usage), 🧜 [Mermaid](#4-mermaid-usage) and 🧩 [Kroki](#17-kroki-diagrams) diagrams (Graphviz, D2, BPMN, Vega-Lite and more).
- 🎬 [Media](#5-media-usage) embeds from a plain link: YouTube, Vimeo, Spotify, SoundCloud, GitHub Gist, CodePen, Loom, Bilibili, asciinema, video and audio files.
- 🧬 [Markdown inside HTML](#6-hybrid-html-with-markdown) blocks.
- 🩹 [Markdown polyfills](#7-markdown-polyfill) such as `==highlight==` and escaped ordered lists.
- 😄 [Emoji](#8-emoji-usage) from `:shortcodes:`.
- 🛠️ [Modify any element](#9-modifying-element-usage) of the page with CSS selectors.
- 🔎 [Search index](#10-search-index-usage) of the site's content as JSON.
- 💡 [GitHub alerts](#11-github-alerts-usage) (`> [!NOTE]`, `> [!WARNING]`, ...) and Obsidian-style callouts with custom titles and folding.
- 🔗 [Link check](#12-link-check-usage) of internal links and anchors at build time.
- 🏷️ [Code block titles](#13-code-block-titles) with `title="…"`.
- 🗂️ [Content tabs](#14-content-tabs) with MkDocs' `=== "Label"` syntax, without JavaScript.
- 🐙 [GitHub references](#15-github-references): `#123`, `owner/repo#45`, `@user` and commit SHAs.
- ⚓ [Heading anchors](#16-heading-anchors) to link to any section.
- 🖼️ [Image sizes and lazy loading](#18-image-sizes-and-lazy-loading) for faster pages.
- 📷 [Figure captions](#19-figure-captions) from image titles.
- 🗺️ [Maps and 3D models](#20-maps-and-3d-models) from GeoJSON, TopoJSON and STL blocks.
- ⌨️ [Keyboard keys](#21-keyboard-keys) such as `++ctrl+alt+del++`.
- 📝 [Wiki links](#22-wiki-links) such as `[[Page Name]]` and `![[image.png]]`, as Obsidian writes them.
- 📄 [Pagination](#23-pagination) of posts and collections with clean URLs, [archives](#grouping-and-archives) by tag or any field, and [Load more](#load-more-and-infinite-scroll); replaces jekyll-paginate and jekyll-paginate-v2.
- 🛰️ [Sitemap](#24-sitemap) and `robots.txt` without unpublished or duplicate pages; replaces jekyll-sitemap.
- 📡 [Feeds](#25-feed) that read well in any feed reader, with a feed per tag or category; replaces jekyll-feed.
- 🔍 [SEO](#26-seo) tags, even for themes without `{% seo %}`; replaces jekyll-seo-tag.
- 🎨 [Artwork](#27-artwork): social cards, backgrounds and thumbnails made for each post.
- ⚡ [Build cache and parallel processing](#%EF%B8%8F-configuration) for large sites.

<!-- #endregion features -->

## 🧭 Table of Contents

- [Why Spaceship?](#-why-spaceship)
- [Features](#-features)
- [Requirements](#-requirements)
- [Installation](#%EF%B8%8F-installation)
- [Configuration](#%EF%B8%8F-configuration)
- [Usage](#-usage)
  - [1. Table Usage](#1-table-usage)
    - [1.1 Rowspan and Colspan](#rowspan-and-colspan)
    - [1.2 Multiline](#multiline)
    - [1.3 Headerless](#headerless)
    - [1.4 Cell Alignment](#cell-alignment)
    - [1.5 Cell Markdown](#cell-markdown)
    - [1.6 Cell Inline Attributes](#cell-inline-attributes)
  - [2. MathJax Usage](#2-mathjax-usage)
    - [2.1 Performance Optimization](#21-performance-optimization)
    - [2.2 How to use?](#22-how-to-use)
  - [3. PlantUML Usage](#3-plantuml-usage)
  - [4. Mermaid Usage](#4-mermaid-usage)
  - [5. Media Usage](#5-media-usage)
    - [5.1 Youtube Usage](#youtube-usage)
    - [5.2 Vimeo Usage](#vimeo-usage)
    - [5.3 DailyMotion Usage](#dailymotion-usage)
    - [5.4 Spotify Usage](#spotify-usage)
    - [5.4 Spotify Podcast Usage](#spotify-podcast-usage)
    - [5.5 SoundCloud Usage](#soundcloud-usage)
    - [5.6 GitHub Gist Usage](#github-gist-usage)
    - [5.7 CodePen Usage](#codepen-usage)
    - [5.8 CodeSandbox Usage](#codesandbox-usage)
    - [5.9 Loom Usage](#loom-usage)
    - [5.10 Bilibili Usage](#bilibili-usage)
    - [5.11 asciinema Usage](#asciinema-usage)
    - [5.12 General Video Usage](#general-video-usage)
    - [5.13 General Audio Usage](#general-audio-usage)
  - [6. Hybrid HTML with Markdown](#6-hybrid-html-with-markdown)
  - [7. Markdown Polyfill](#7-markdown-polyfill)
    - [7.1 Escape Ordered List](#71-escape-ordered-list)
    - [7.2 Highlight](#72-highlight)
  - [8. Emoji Usage](#8-emoji-usage)
    - [8.1 Emoji Customizing](#81-emoji-customizing)
  - [9. Modifying Element Usage](#9-modifying-element-usage)
  - [10. Search Index Usage](#10-search-index-usage)
  - [11. GitHub Alerts Usage](#11-github-alerts-usage)
    - [11.1 Custom Titles](#111-custom-titles)
    - [11.2 Foldable Alerts](#112-foldable-alerts)
    - [11.3 Callout Types](#113-callout-types)
  - [12. Link Check Usage](#12-link-check-usage)
  - [13. Code Block Titles](#13-code-block-titles)
  - [14. Content Tabs](#14-content-tabs)
  - [15. GitHub References](#15-github-references)
  - [16. Heading Anchors](#16-heading-anchors)
  - [17. Kroki Diagrams](#17-kroki-diagrams)
  - [18. Image Sizes and Lazy Loading](#18-image-sizes-and-lazy-loading)
  - [19. Figure Captions](#19-figure-captions)
  - [20. Maps and 3D Models](#20-maps-and-3d-models)
  - [21. Keyboard Keys](#21-keyboard-keys)
  - [22. Wiki Links](#22-wiki-links)
  - [23. Pagination](#23-pagination)
    - [23.1 Quick Start](#quick-start)
    - [23.2 Config](#config)
    - [23.3 `where`](#where)
    - [23.4 `sort`](#sort)
    - [23.5 The `paginator` Object](#the-paginator-object)
    - [23.6 The `{% pagination %}` Tag](#the--pagination--tag)
    - [23.7 Grouping and Archives](#grouping-and-archives)
    - [23.8 Group Navigation](#group-navigation)
    - [23.9 Lists and Series Navigation](#lists-and-series-navigation)
    - [23.10 Stable Page Numbers](#stable-page-numbers)
    - [23.11 Overview Pages](#overview-pages)
    - [23.12 Pages Defined in Config](#pages-defined-in-config)
    - [23.13 Pages Without Layout Files](#pages-without-layout-files)
    - [23.14 Load More and Infinite Scroll](#load-more-and-infinite-scroll)
    - [23.15 Data Attributes](#data-attributes)
    - [23.16 Search-Friendly Page Metadata](#search-friendly-page-metadata)
    - [23.17 Migrating from jekyll-paginate or jekyll-paginate-v2](#migrating-from-jekyll-paginate-or-jekyll-paginate-v2)
  - [24. Sitemap](#24-sitemap)
    - [24.1 Sitemap Options](#sitemap-options)
    - [24.2 What the Sitemap Lists](#what-the-sitemap-lists)
    - [24.3 Translations (hreflang)](#translations-hreflang)
    - [24.4 Migrating from jekyll-sitemap](#migrating-from-jekyll-sitemap)
  - [25. Feed](#25-feed)
    - [25.1 Feed Options](#feed-options)
    - [25.2 What the Feeds List](#what-the-feeds-list)
    - [25.3 Feed-Safe Content](#feed-safe-content)
    - [25.4 Group Feeds](#group-feeds)
    - [25.5 More Feeds](#more-feeds)
    - [25.6 Archived Feeds](#archived-feeds)
    - [25.7 Migrating from jekyll-feed](#migrating-from-jekyll-feed)
  - [26. SEO](#26-seo)
    - [26.1 SEO Options](#seo-options)
    - [26.2 Config and Front Matter](#config-and-front-matter)
    - [26.3 Filling the Head](#filling-the-head)
    - [26.4 Migrating from jekyll-seo-tag](#migrating-from-jekyll-seo-tag)
  - [27. Artwork](#27-artwork)
    - [27.1 Artwork Options](#artwork-options)
    - [27.2 Front Matter](#front-matter)
    - [27.3 Custom Artworks](#custom-artworks)
    - [27.4 Converting to PNG](#converting-to-png)
- [Credits](#-credits)
- [Contributing](#-contributing)
- [License](#-license)

## 💼 Requirements
<!-- #region requirements -->

- Ruby >= 2.3.0
- Jekyll >= 3.6, < 5.0

Every change is tested on these versions:

| Ruby | Jekyll 3.10 (GitHub Pages) | Jekyll 4.4 |
| ---- | :------------------------: | :--------: |
| 3.2  | ✓                          | ✓          |
| 3.3  | ✓                          | ✓          |
| 3.4  | ✓                          | ✓          |
| 4.0  | ✓                          | ✓          |

Older versions within the requirements above should work, but they are not
tested. Ruby 4.1 is not supported yet, because Jekyll's `eventmachine`
dependency does not build on it.

<!-- #endregion requirements -->

## 🛠️ Installation
<!-- #region installation -->

Add jekyll-spaceship plugin in your site's `Gemfile`, and run `bundle install`.

```ruby
# If you have any plugins, put them here!
group :jekyll_plugins do
  gem 'jekyll-spaceship'
end
```

Or you better like to write in one line:

```ruby
gem 'jekyll-spaceship', group: :jekyll_plugins
```

Add jekyll-spaceship to the `plugins:` section in your site's `_config.yml`.

```yml
plugins:
  - jekyll-spaceship
```

**💡 Tip:** Note that GitHub Pages runs in `safe` mode and only allows [a set of whitelisted plugins](https://pages.github.com/versions/). To use the gem in GitHub Pages, you need to build locally or use CI (e.g. [GitHub Actions](https://docs.github.com/en/actions)) and deploy to your `gh-pages` branch.

### Additions for Unlimited GitHub Pages

* Here is a GitHub Action named [jekyll-deploy-action](https://github.com/jeffreytse/jekyll-deploy-action) for Jekyll site deployment conveniently. 👍
* Here is a [Jekyll site](https://github.com/jeffreytse/jekyll-jeffreytse-blog) using Travis to build and deploy to GitHub Pages for your references.

<!-- #endregion installation -->

## ⚙️ Configuration
<!-- #region configuration -->

This plugin runs with the following configuration options by default. Alternative settings for these options can be explicitly specified in the configuration file `_config.yml`.

```yml
# Where things are
jekyll-spaceship:
  # default enabled processors
  processors:
    - table
    - mathjax
    - plantuml
    - mermaid
    - polyfill
    - alert
    - code
    - tabs
    - figure
    - media
    - emoji
    - element
    - paginate
  cache: true # reuse processed pages and fetched images between builds
  parallel: false # true or a worker count to process pages on several cores
  mathjax:
    src:
      - https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-mml-chtml.js
    config:
      tex:
        inlineMath:
          - ['$','$']
          - ['\(','\)']
        displayMath:
          - ['$$','$$']
          - ['\[','\]']
    dollars: # how a single $ pairs (see "2.2 How to use?")
      allow_space: false  # true: `$ x $`, with whitespace just inside, is math
      allow_digits: false # true: a digit may follow the closing $
    optimize: # optimization on building stage to check and add mathjax scripts
      enabled: true # value `false` for adding to all pages
      include: []   # include patterns for math expressions checking (regexp)
      exclude: []   # exclude patterns for math expressions checking (regexp)
  plantuml:
    # 'pre-fetch' fetches the SVG while building; 'pre-build' and
    # 'pre-build-inline' render it locally with PlantUML (see below)
    mode: default
    css:
      class: plantuml
    syntax:
      code: 'plantuml!'
      custom: ['@startuml', '@enduml']
    jar: null          # plantuml.jar for local rendering, else `plantuml` on PATH
    java: java         # java command running the jar
    plantuml_args: []  # extra command line arguments for local rendering
    svg_dir: assets/plantuml
    server_fallback: true  # false: never send a diagram local rendering failed on to the server
    timeout:           # seconds, for pre-fetch
      open: 5          # to connect to the server
      read: 15         # to wait for its answer
    src: https://www.plantuml.com/plantuml/svg/  # {encoded} or {hexcode} mark where the diagram goes
  mermaid:
    # 'pre-fetch' fetches the SVG while building; 'pre-build' and
    # 'pre-build-inline' render it locally with Mermaid CLI (see below)
    mode: default
    css:
      class: mermaid
    syntax:
      code: 'mermaid!'
      custom: ['@startmermaid', '@endmermaid']
    config:
      theme: default
    mmdc_args: []           # extra Mermaid CLI arguments for local modes
    mmdc_timeout: 60        # seconds Mermaid CLI may take for a diagram
    svg_dir: assets/mermaid # where 'pre-build' writes SVG files
    server_fallback: true   # false: never send a diagram local rendering failed on to mermaid.ink
    timeout:                # seconds, for pre-fetch
      open: 5               # to connect to the server
      read: 15              # to wait for its answer
    src: https://mermaid.ink/svg/pako:{pako}  # {pako} (compressed) or {code} (base64) mark where the diagram goes
  media:
    privacy: true   # YouTube from youtube-nocookie.com, Vimeo with dnt=1
    loading: lazy   # lazy or eager
    facade: false   # YouTube: a thumbnail, the player loads on click
    default:
      id: 'media-{id}'
      class: 'media'
      width: '100%'
      height: 350
      frameborder: 0
      style: 'max-width: 600px;outline: none'
      allow: 'encrypted-media; picture-in-picture; fullscreen'
  emoji:
    format: unicode  # unicode (characters) or image
    css:
      class: emoji
    exclude: []  # CSS selectors skipped, on top of code, pre, kbd and samp
    src: https://github.githubassets.com/images/icons/emoji/  # for images
  polyfill:
    highlight: true # ==text== highlights text with <mark>
```

<!-- #region processors-option -->

Listing `processors` replaces the default list. To add a processor that is not
on by default, start the list with `defaults`:

```yml
jekyll-spaceship:
  processors:
    - defaults
    - sitemap
    - feed
    - seo
```

Processors and their settings are named without the `-processor` suffix
(`sitemap`, `sitemap:`); the full names (`sitemap-processor`) still work. A
processor that doesn't exist is named in a warning. Given settings under both
names, they are merged, the short one winning, with a warning.

<!-- #endregion processors-option -->

#### Build cache

Like a compiler cache, the plugin remembers the result of processing each
page and reuses it while the page is unchanged, so rebuilds only process the
pages you edited. A cached result is only used with the same page content,
site configuration, plugin version and dependency versions (Kramdown,
Nokogiri, gemoji...), so the output is always what a fresh build would give.
With `mode: pre-fetch`, PlantUML and Mermaid images are cached the same way,
so unchanged diagrams aren't downloaded again; failed downloads are never
cached.

On Jekyll 4 the cache is kept in Jekyll's disk cache (`.jekyll-cache`), which
`jekyll clean`, `--disable-disk-cache` and configuration changes clear. On
Jekyll 3 it is kept in memory while `jekyll serve` runs. Set `cache: false`
to process every page on every build.

CI runners start from a clean checkout, so every CI build is a cold build
unless `.jekyll-cache` is kept between runs. On GitHub Actions, restore it
before the build step (Jekyll 4):

```yaml
      - uses: actions/cache@v6
        with:
          path: .jekyll-cache
          # a cache entry can't be updated, so save a new one on every run
          # and restore the latest one; stale results are never used
          key: jekyll-${{ runner.os }}-${{ github.run_id }}
          restore-keys: jekyll-${{ runner.os }}-
```

Only pages whose content, configuration or dependencies changed since the
cached build are processed again. Results of pages a full build no longer
renders are dropped, so the cache doesn't grow over time. If your site is
built in a subdirectory, use its `.jekyll-cache`, or the `cache_dir` set in
its configuration.

#### Parallel processing

Set `parallel: true` to process rendered pages on every CPU core, or give
a worker count (e.g. `parallel: 4`). Once Jekyll has rendered every page,
the pages are split across forked worker processes; the output is the same
as without it. It helps sites with many pages using tables, math, emoji or
media: on 300 such pages, the time the plugin adds to a build drops by about
two thirds with 8 workers. Pages already in the build cache, and builds with
few pages to process, don't use workers.

Things to know before turning it on:

- The pages are processed after Jekyll's `:post_render` hooks of pages and
  documents, so another plugin's hook there (e.g. a minifier) sees the page
  before this plugin changed it. Plugins working at `:post_write`, or at
  `:site, :post_render` with a normal or lower priority, see the final page.
- It needs `fork`, so it is ignored on Windows and JRuby.
- Custom processors' html stage runs in a worker process: keep what the
  page needs in `page_state`, as with the build cache.

#### Per-page processors
<!-- #region per-page-processors -->

A page, post or collection document can turn the plugin off, or choose
its processors, in its front matter. The processors must also be enabled
in `_config.yml`.

```yaml
---
jekyll-spaceship: false # leave this page as Kramdown renders it
---
```

```yaml
---
jekyll-spaceship:
  processors: # only these run on this page
    - table
    - mathjax # the -processor suffix is optional
---
```

Pages without the key use every enabled processor.

<!-- #endregion per-page-processors -->

<!-- #endregion configuration -->

## 📚 Usage
<!-- #region usage -->

### 1. Table Usage
<!-- #region table -->

**For now, these extended features are provided:**

- Cells spanning multiple columns
- Cells spanning multiple rows
- Cells text align separately
- Table header not required
- Grouped table header rows or data rows

Noted that GitHub filters out style property, so the example displays with the obsolete align property. But in actual this plugin outputs style property with text-align CSS attribute.

Only tables written in Markdown are handled: a table written in HTML is left as it is. Header cells get a `scope` attribute (`col`, or `colgroup` for a cell spanning columns), unless an attribute list sets one.

#### Rowspan and Colspan

^^ in a cell indicates it should be merged with the cell above.  
This feature is contributed by [pmccloghrylaing](https://github.com/pmccloghrylaing).

Extra pipes at the end of a cell (`||`) make it span the next columns, which take the place of the empty cells at the end of the row; the cells after it are kept when they have content. A row whose cells are all merged into the cells above is removed, and those cells span one row less.

```markdown
|              Stage | Direct Products | ATP Yields |
| -----------------: | --------------: | ---------: |
|         Glycolysis |          2 ATP              ||
| ^^                 |          2 NADH |   3--5 ATP |
| Pyruvaye oxidation |          2 NADH |      5 ATP |
|  Citric acid cycle |          2 ATP              ||
| ^^                 |          6 NADH |     15 ATP |
| ^^                 |         2 FADH2 |      3 ATP |
|                               30--32 ATP        |||
```

Code above would be parsed as:

<table>
<thead>
<tr>
<th align="right">Stage</th>
<th align="right">Direct Products</th>
<th align="right">ATP Yields</th>
</tr>
</thead>
<tbody>
<tr>
<td align="right" rowspan="2">Glycolysis</td>
<td align="right" colspan="2">2 ATP</td>
</tr>
<tr>
<td align="right">2 NADH</td>
<td align="right">3–5 ATP</td>
</tr>
<tr>
<td align="right">Pyruvaye oxidation</td>
<td align="right">2 NADH</td>
<td align="right">5 ATP</td>
</tr>
<tr>
<td align="right" rowspan="3">Citric acid cycle</td>
<td align="right" colspan="2">2 ATP</td>
</tr>
<tr>
<td align="right">6 NADH</td>
<td align="right">15 ATP</td>
</tr>
<tr>
<td align="right">2 FADH2</td>
<td align="right">3 ATP</td>
</tr>
<tr>
<td align="right" colspan="3">30–32 ATP</td>
</tr>
</tbody>
</table>

#### Multiline

A backslash at end to join cell contents with the following lines.  
This feature is contributed by [Lucas-C](https://github.com/Lucas-C).

```markdown
| :    Easy Multiline   : |||
| :----- | :----- | :------ |
| Apple  | Banana | Orange  \
| Apple  | Banana | Orange  \
| Apple  | Banana | Orange
| Apple  | Banana | Orange  \
| Apple  | Banana | Orange  |
| Apple  | Banana | Orange  |
```

Code above would be parsed as:

<table>
<thead>
<tr>
<th align="center" colspan="3">Easy Multiline</th>
</tr>
</thead>
<tbody>
<tr>
<td align="left">Apple<br>Apple<br>Apple</td>
<td align="left">Banana<br>Banana<br>Banana</td>
<td align="left">Orange<br>Orange<br>Orange</td>
</tr>
<tr>
<td align="left">Apple<br>Apple</td>
<td align="left">Banana<br>Banana</td>
<td align="left">Orange<br>Orange</td>
</tr>
<tr>
<td align="left">Apple</td>
<td align="left">Banana</td>
<td align="left">Orange</td>
</tr>
</tbody>
</table>

#### Headerless

Table header can be eliminated.

```markdown
|--|--|--|--|--|--|--|--|
|♜| |♝|♛|♚|♝|♞|♜|
| |♟|♟|♟| |♟|♟|♟|
|♟| |♞| | | | | |
| |♗| | |♟| | | |
| | | | |♙| | | |
| | | | | |♘| | |
|♙|♙|♙|♙| |♙|♙|♙|
|♖|♘|♗|♕|♔| | |♖|
```

Code above would be parsed as:

<table>
<tbody>
<tr>
<td>♜</td>
<td></td>
<td>♝</td>
<td>♛</td>
<td>♚</td>
<td>♝</td>
<td>♞</td>
<td>♜</td>
</tr>
<tr>
<td></td>
<td>♟</td>
<td>♟</td>
<td>♟</td>
<td></td>
<td>♟</td>
<td>♟</td>
<td>♟</td>
</tr>
<tr>
<td>♟</td>
<td></td>
<td>♞</td>
<td></td>
<td></td>
<td></td>
<td></td>
<td></td>
</tr>
<tr>
<td></td>
<td>♗</td>
<td></td>
<td></td>
<td>♟</td>
<td></td>
<td></td>
<td></td>
</tr>
<tr>
<td></td>
<td></td>
<td></td>
<td></td>
<td>♙</td>
<td></td>
<td></td>
<td></td>
</tr>
<tr>
<td></td>
<td></td>
<td></td>
<td></td>
<td></td>
<td>♘</td>
<td></td>
<td></td>
</tr>
<tr>
<td>♙</td>
<td>♙</td>
<td>♙</td>
<td>♙</td>
<td></td>
<td>♙</td>
<td>♙</td>
<td>♙</td>
</tr>
<tr>
<td>♖</td>
<td>♘</td>
<td>♗</td>
<td>♕</td>
<td>♔</td>
<td></td>
<td></td>
<td>♖</td>
</tr>
</tbody>
</table>

#### Cell Alignment

Markdown table syntax use colons ":" for forcing column alignment.  
Therefore, here we also use it for forcing cell alignment.

Table cell can be set alignment separately: `: text` aligns it left, `text :` right and `: text :` centers it. A marker is a colon apart from the text, with a space between them, so `:smile:`, `done :x:` or `10:` stay as they are.

```markdown
| :        Fruits \|\| Food       : |||
| :--------- | :-------- | :--------  |
| Apple      | : Apple : | Apple      \
| Banana     |   Banana  | Banana     \
| Orange     |   Orange  | Orange     |
| :   Rowspan is 4    : || How's it?  |
|^^    A. Peach         ||   1. Fine :|
|^^    B. Orange        ||^^ 2. Bad   |
|^^    C. Banana        ||  It's OK!  |
```

Code above would be parsed as:

<table>
<thead>
<tr>
<th align="center" colspan="3" scope="colgroup">Fruits || Food</th>
</tr>
</thead>
<tbody>
<tr>
<td align="left">Apple<br>Banana<br>Orange</td>
<td align="center">Apple<br>Banana<br>Orange</td>
<td align="left">Apple<br>Banana<br>Orange</td>
</tr>
<tr>
<td align="center" rowspan="3" colspan="2">
Rowspan is 4
<br>A. Peach
<br>B. Orange
<br>C. Banana
</td>
<td align="left">How's it?</td>
</tr>
<tr>
<td align="right">
<ol>
<li>Fine</li>
<li>Bad</li>
</ol>
</td>
</tr>
<tr>
<td align="left">It's OK!</td>
</tr>
</tbody>
</table>

The row of `B. Orange` and `2. Bad` has only merged cells (`^^`), so it is removed: the cell starting with `Rowspan is 4` spans the 3 rows left.

#### Cell Markdown

Sometimes we may need some abundant content (e.g., mathjax, image, video) in Markdown table  
Therefore, here we also make markown syntax possible inside a cell.

Inline math (`$...$`, `\(...\)`) is kept as written, for MathJax to render. HTML escaped in a cell (`&lt;b&gt;` or `\<b>`) stays text, as Kramdown keeps it.

```markdown
| :                   MathJax \|\| Image                 : |||
| :------------ | :-------- | :----------------------------- |
| Apple         | : Apple : | Apple                          \
| Banana        | Banana    | Banana                         \
| Orange        | Orange    | Orange                         |
| :     Rowspan is 4     : || :        How's it?           : |
| ^^     A. Peach          ||    1. ![example][cell-image]   |
| ^^     B. Orange         || ^^ 2. $I = \int \rho R^{2} dV$ |
| ^^     C. Banana         || **It's OK!**                   |

[cell-image]: https://jekyllrb.com/img/octojekyll.png "An exemplary image"
```

Code above would be parsed as:

<table>
<thead>
<tr>
<th align="center" colspan="3" scope="colgroup">MathJax || Image</th>
</tr>
</thead>
<tbody>
<tr>
<td align="left">Apple<br>Banana<br>Orange</td>
<td align="center">Apple<br>Banana<br>Orange</td>
<td align="left">Apple<br>Banana<br>Orange</td>
</tr>
<tr>
<td align="center" rowspan="3" colspan="2">
Rowspan is 4
<br>A. Peach
<br>B. Orange
<br>C. Banana
</td>
<td align="center">How's it?</td>
</tr>
<tr>
<td align="left">
<ol>
<li><img src="https://jekyllrb.com/img/octojekyll.png" alt="example" title="An exemplary image"></li>
<li>$I = \int \rho R^{2} dV$</li>
</ol>
</td>
</tr>
<tr>
<td align="left"><strong>It's OK!</strong></td>
</tr>
</tbody>
</table>

The image is the one written in the cell, at its own size. The formula is kept as its TeX source: with the [MathJax processor](#2-mathjax-usage), MathJax renders it on the page.

#### Cell Inline Attributes

This feature is very useful for custom cell such as using inline style. (e.g., background, color, font)  
The idea and syntax comes from the [Maruku](http://maruku.rubyforge.org/) package.  

[](https://kramdown.gettalong.org/syntax.html#block-ials)

Following are some examples of attributes definitions (ALDs) and afterwards comes the syntax explanation:

```markdown
{:ref-name: #id .cls1 .cls2}
{:second: ref-name #id-of-other title="hallo you"}
{:other: ref-name second}
```

An ALD line has the following structure:

- a left brace, optionally preceded by up to three spaces,
- followed by a colon, the id and another colon,
- followed by attribute definitions (allowed characters are backslash-escaped closing braces or any character except a not escaped closing brace),
- followed by a closing brace and optional spaces until the end of the line.

If there is more than one ALD with the same reference name, the attribute definitions of all the ALDs are processed like they are defined in one ALD.

An inline attribute list (IAL) is used to attach attributes to another element.  
Here are some examples for span IALs:

```markdown
{: #id .cls1 .cls2} <!-- #id <=> id="id", .cls1 .cls2 <=> class="cls1 cls2" -->
{: ref-name title="hallo you"}
{: ref-name class='.cls3' .cls4}
```

Event handler attributes (`on...`, e.g. `onclick`) are not set on table cells: they are dropped, with a warning.

Here is an example for custom table cell with IAL:

```markdown
{:color-style: style="background: black;"}
{:color-style: style="color: white;"}
{:text-style: style="font-weight: 800; text-decoration: underline;"}

|:             Here's an Inline Attribute Lists example                :||||
| ------- | ------------------ | -------------------- | ------------------ |
|:       :|:  <div style="color: red;"> &lt; Normal HTML Block > </div> :|||
| ^^      |   Red    {: .cls style="background: orange" }                |||
| ^^ IALs |   Green  {: #id style="background: green; color: white" }    |||
| ^^      |   Blue   {: style="background: blue; color: white" }         |||
| ^^      |   Black  {: color-style text-style }                         |||
```

Code above would be parsed as:

<img width="580px" src="https://user-images.githubusercontent.com/9413601/88461592-738afb00-ced7-11ea-9aac-3179023742b0.png" alt="IALs">

Additionally, [here](https://kramdown.gettalong.org/syntax.html#block-ials) you can learn more details about IALs.

<!-- #endregion table -->

### 2. MathJax Usage
<!-- #region mathjax -->

[MathJax](http://www.mathjax.org/) is an open-source JavaScript display engine for LaTeX, MathML, and AsciiMath notation that works in all modern browsers.

Some of the main features of MathJax include:

- High-quality display of LaTeX, MathML, and AsciiMath notation in HTML pages
- Supported in most browsers with no plug-ins, extra fonts, or special
  setup for the reader
- Easy for authors, flexible for publishers, extensible for developers
- Supports math accessibility, cut-and-paste interoperability, and other
  advanced functionality
- Powerful API for integration with other web applications

#### 2.1 Performance optimization

At building stage, the MathJax engine script will be added by automatically checking whether there is a math expression in the page, this feature can help you improve the page performance  on loading speed.

A page whose layout already loads MathJax (a `<script>` whose `src`
contains `mathjax`, or an inline script setting `MathJax` or
`window.MathJax`) gets neither the config nor the script a second time.

<!-- #region csp-mathjax -->

The config is added as an inline `<script>` (`MathJax={...}`) before the
MathJax script. With the default config it is the same on every page, so a
`Content-Security-Policy` can allow it by its hash:
`'sha256-Sp6WiBivEhkdpTCmmw3uv9/oeZZEB8glM51sKMeeJSs='`. Any change to
`config` changes the script, and so its hash.

<!-- #endregion csp-mathjax -->

#### 2.2 How to use?

Put your math expression within \$...\$

```markdown
$a * b = c ^ b$
```

```markdown
$2^{\frac{n-1}{3}}$
```

```markdown
$\int\_a^b f(x)\,dx.$
```

Code above would be parsed as:

<image alt="MathJax Expression" height="180" src="https://user-images.githubusercontent.com/9413601/82814245-5a5ed180-9ec9-11ea-9d5b-fba303c627ac.png"></image>

Display math goes within `$$...$$` (or `\[...\]`), and inline math can
also go within `\(...\)`.

A single `$` follows the Pandoc rule: it opens math only before a
non-space character, and closes it only after a non-space character that
isn't followed by a digit. So prices are left as text: in
`Costs $5 for *one* and $10 for two.`, there is no math, and `*one*` is
emphasis. `$ x $`, with whitespace just inside, isn't math either: write
`$x$`.

> [!WARNING]
> Breaking change: `$ x $`, with whitespace just inside the dollars, was
> math in earlier versions and no longer is. A page holding one gets a
> build warning naming the page, once per page (text that looks like a
> price, with a digit right after the `$`, gets none). Write `$x$`, or keep
> the earlier rule:

```yml
jekyll-spaceship:
  mathjax:
    dollars:
      allow_space: true  # `$ x $` is math
      allow_digits: false # true: math may close right before a digit, `$x$5`
```

The same rule tells the other processors what is math, which they leave
alone: emoji in `$...$` stay as written, and so does `==` (highlight). If
`config.tex.inlineMath` has no `['$','$']` pair, a single `$` is never
math, and if `displayMath` has no `['$$','$$']` pair, neither is `$$`.

Write `\$` for a literal dollar sign. It shows as `$` on every page: MathJax
shows it on pages with math, and on pages without math it is written as
`$`. MathJax in the browser doesn't apply the rule above, so on a page with
math, write `\$` for each dollar sign that isn't math.

Math is only looked for in text that Markdown reads as text: code (inline,
fenced or indented), link and image URLs, and HTML blocks whose content
Markdown leaves as it is (a `<div>` without `markdown="1"`, for example) are
left as written.

A LaTeX environment such as `\begin{align}...\end{align}` needs `$$`
around it:

```markdown
$$
\begin{align}
x &= y \\
z &= w
\end{align}
$$
```

Math can't contain a blank line, which ends the paragraph holding it. Only
display math written as a block of its own can: `$$` alone on its first and
last lines, with a blank line before and after.

<!-- #endregion mathjax -->

### 3. PlantUML Usage
<!-- #region plantuml -->

[PlantUML](https://plantuml.com) is a component that allows to quickly write:

- sequence diagram,
- use case diagram,
- class diagram,
- activity diagram,
- component diagram,
- state diagram,
- object diagram

There are two ways to create a diagram in your Jekyll blog page:

````
```plantuml!
Bob -> Alice : hello world
```
````

or

```markdown
@startuml
Bob -> Alice : hello
@enduml
```

Code above would be parsed as:

![PlantUML Diagram](https://user-images.githubusercontent.com/9413601/82813883-9180b300-9ec8-11ea-8778-f450e0056938.png)

Fences can use backticks or tildes (`~~~plantuml!`), and diagrams work inside
blockquotes, alerts and list items. Code is never a diagram: markers in code
spans (`` `@startuml` ``), in other code blocks (e.g. a `text` block showing a
` ```plantuml! ` example) and in indented code are left as they are. Write
`\@startuml` and `\@enduml` to show the markers as text.

The image's `alt` text is the diagram's `title` (`title Checkout flow`), else
"PlantUML diagram"; images load lazily. An inlined `<svg>` gets `role="img"`
and the same text as its `aria-label`.

#### Where diagrams are rendered

In the default mode each diagram is an `<img>` whose URL holds the diagram
source, in PlantUML's own compressed encoding. Every reader's browser then
loads it from `www.plantuml.com`, which sees their IP address and the page
that referred them, and a site with a Content Security Policy must allow it:
`img-src https://www.plantuml.com`. A diagram whose URL is longer than about
8000 characters, which servers may refuse, is logged with a warning: render
it with the `pre-build` modes instead.

To keep readers away from plantuml.com, either inline the SVG at build time
(`pre-fetch`, `pre-build`, `pre-build-inline`), or run your own PlantUML
server:

```sh
docker run -d -p 8080:8080 plantuml/plantuml-server:jetty
```

```yaml
jekyll-spaceship:
  plantuml:
    mode: pre-fetch                  # only the build asks the server
    src: http://localhost:8080/svg/  # the diagram is appended
    # or mark its place: http://localhost:8080/svg/{encoded}
    # a server taking hex: http://localhost:8080/svg/{hexcode}
```

In the default mode readers' browsers ask the server themselves, so `src`
must then be a server they can reach, e.g. one behind your own domain.

In `pre-fetch` mode the build waits at most `timeout.open` seconds (5) to
connect to the server and `timeout.read` seconds (15) for each diagram. A
server that can't be reached is tried once per build: the next diagrams link
to it without waiting again, and a single warning is logged. The Mermaid and
Kroki processors take the same `timeout` option and skip such servers too.

An SVG fetched from the server or rendered locally is inlined without
scripts, event handler attributes, `javascript:` links, `foreignObject` and
stylesheet `@import`s.

#### Dark mode

Diagrams have a white background by default, which stands out on a dark
page. Make it transparent, or pick a theme, in the diagram:

```
@startuml
skinparam backgroundColor transparent
!theme cyborg
Bob -> Alice : hello
@enduml
```

Settings shared by every diagram can go in a file passed with
`plantuml_args: ['-config', 'plantuml.cfg']` when rendering locally.

#### Links in diagrams

PlantUML links such as `[[https://example.com label]]` can't be clicked in
the default mode: the diagram is an `<img>`, and an image has no links. Write
the diagram's `<svg>` into the page instead, and its links work:

```yaml
jekyll-spaceship:
  plantuml:
    mode: pre-fetch    # or pre-build-inline, see below
```

#### Local PlantUML rendering

By default diagrams are rendered by the PlantUML server, so their source is
sent to `www.plantuml.com` (or the server set in `src`). They can instead be
rendered on your machine or CI runner with PlantUML itself, so builds work
offline and the source never leaves the build.

Install [Java](https://adoptium.net) and [Graphviz](https://graphviz.org)
(needed by most diagrams other than sequence diagrams), then either:

- download `plantuml.jar` from the
  [PlantUML releases](https://github.com/plantuml/plantuml/releases), e.g. into
  the site, and set its path (relative to the site source) in `jar`, or
- install a `plantuml` command on `PATH` (`brew install plantuml`,
  `apt install plantuml`, ...), used when `jar` isn't set.

Then enable local rendering in `_config.yml`:

```yaml
jekyll-spaceship:
  plantuml:
    mode: pre-build
    jar: plantuml.jar  # leave out to use `plantuml` on PATH
```

| Mode | Output |
|------|--------|
| `pre-build` | Writes each diagram to an SVG file under `svg_dir` (default `assets/plantuml`) and links it with an `<img>` element. |
| `pre-build-inline` | Embeds the complete `<svg>` element directly in the page. |

The jar is run as `java -Djava.awt.headless=true -jar <jar> -tsvg -pipe`, with
`plantuml_args` appended (e.g. `['-config', 'plantuml.cfg']` for a shared
skin). Starting Java takes a moment per diagram, but rendered SVGs are kept in
the build cache: a diagram is only rendered again when its code or
`plantuml_args` change.

A diagram with errors shows PlantUML's error image, as the server would, and
logs PlantUML's message. If Java, the jar or `plantuml` is missing, or
PlantUML fails otherwise, a warning is logged and the diagram falls back to
`pre-fetch` (which sends it to the server), then to the configured URL: a
missing PlantUML never breaks the build.

To make sure no diagram ever leaves the build, set `server_fallback: false`:
a diagram PlantUML can't render locally is then shown as its source, in a
code block, with a warning, and nothing is sent to the server.

```yaml
jekyll-spaceship:
  plantuml:
    mode: pre-build
    server_fallback: false
```

On GitHub Actions, Java and Graphviz can be installed with:

```yaml
      - uses: actions/setup-java@v6
        with:
          distribution: temurin
          java-version: '21'

      - name: Install Graphviz
        run: sudo apt-get update && sudo apt-get install -y graphviz
```

<!-- #endregion plantuml -->

### 4. Mermaid Usage
<!-- #region mermaid -->

[Mermaid](https://mermaid.js.org/) is a Javascript based diagramming and charting tool. It generates diagrams flowcharts and more, using markdown-inspired text for ease and speed.

It allows to quickly write:

- flow chart,
- pie chart,
- sequence diagram,
- class diagram,
- state diagram,
- entity relationship diagram,
- user journey,
- gantt

There are two ways to create a diagram in your Jekyll blog page:

````
```mermaid!
pie title Pets adopted by volunteers
  "Dogs" : 386
  "Cats" : 85
  "Rats" : 35
```
````

or

```markdown
@startmermaid
pie title Pets adopted by volunteers
  "Dogs" : 386
  "Cats" : 85
  "Rats" : 35
@endmermaid
```

Code above would be parsed as:

![Mermaid Diagram](https://user-images.githubusercontent.com/9413601/85282355-2e317300-b4be-11ea-9c30-8f9d61540d14.png)

GitHub renders ` ```mermaid ` blocks (without `!`) itself. To use the same
Markdown on GitHub and on your site, e.g. a `README.md` published as the home
page, make that the fence name:

```yaml
jekyll-spaceship:
  mermaid:
    syntax:
      code: mermaid
```

Then the plugin renders ` ```mermaid ` blocks, and no Mermaid script needs to
be added to your pages. Only that exact name is matched, so ` ```mermaid! `
blocks are left as code blocks.

Fences can use backticks or tildes (`~~~mermaid!`), and diagrams work inside
blockquotes, alerts and list items. Anything after the fence name, e.g.
attributes as in ` ```mermaid! {.big} `, is ignored: it is not part of the
diagram. Code is never a diagram: markers in code spans (`` `@startmermaid` ``,
```` ```mermaid! inline``` ````), in other code blocks (e.g. a `text` block
showing a ` ```mermaid! ` example) and in indented code are left as they are.
Write `\@startmermaid` and `\@endmermaid` to show the markers as text.

The image's `alt` text is the diagram's `accTitle` (`accTitle: Login flow`),
else the `title` in the diagram's front matter, else "Mermaid diagram"; images
load lazily. An inlined `<svg>` gets `role="img"` and the same text as its
`aria-label`, unless Mermaid labelled it already.

#### Where diagrams are rendered

In the default mode each diagram is an `<img>` whose URL holds the diagram
source and its `config`, compressed, so the source is sent to mermaid.ink.
Every reader's browser then loads the image from `mermaid.ink`, which sees
their IP address and the page that referred them, and a site with a Content
Security Policy must allow it: `img-src https://mermaid.ink`.

In `src`, `{pako}` marks where the compressed diagram goes, and `{code}` where
it goes in base64, uncompressed, which makes much longer URLs. A `src` without
a placeholder gets the diagram appended in base64. A diagram whose URL is
longer than about 8000 characters, which servers may refuse, is logged with a
warning: render it with the `pre-build` modes instead. A `src` with any other
placeholder is logged, and its diagrams are shown as code blocks.

`pre-fetch` asks mermaid.ink while building and writes each SVG into the page,
so readers' browsers don't contact mermaid.ink, though the build still sends
it the diagrams. Each inlined SVG gets its own id, so several diagrams on one
page keep their own styles. The build waits at most `timeout.open` seconds (5)
to connect and `timeout.read` seconds (15) for each diagram. If mermaid.ink
can't be reached or fails, the diagram links to it as in the default mode; if
it refuses a diagram, e.g. one with a syntax error, the diagram's source is
shown as a ` ```mermaid ` code block instead of a broken image. Either way a
warning names the page.

To keep diagrams private, render them on your machine or CI runner with a
`pre-build` mode and set `server_fallback: false`, so they never fall back to
mermaid.ink (see [Local pre-build rendering](#local-pre-build-rendering)).

#### Diagram size

In the default mode, a diagram from mermaid.ink is an `<img>` whose SVG has
`width="100%"`, so even a small diagram is stretched to the full width of the
page. Inline diagrams keep their natural size, capped at the page width:

```yaml
jekyll-spaceship:
  mermaid:
    mode: pre-fetch    # or pre-build-inline, see below
```

To keep `<img>` diagrams, limit them with CSS instead, e.g.
`img.mermaid { max-width: 40rem; }`.

#### Font Awesome icons

Mermaid shows Font Awesome icons written as `fa:fa-user`, for example
`A((User<br>fa:fa-user))`. In the default mode, the diagram is an `<img>`, and
browsers load no stylesheets or fonts for an SVG shown as an image, so the
icons are left out. To show them, write the diagram's `<svg>` into the page:

```yaml
jekyll-spaceship:
  mermaid:
    mode: pre-fetch
```

An inlined SVG loads no stylesheet from another site: the `@import` of Font
Awesome in mermaid.ink's SVGs is removed, as a Content Security Policy would
block it. Load Font Awesome in your layout instead, e.g.
`<link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/7.2.0/css/all.min.css">`.
`pre-build` writes `.svg` files shown as images, so it can't show the icons
either.

#### Local pre-build rendering

Diagrams can be rendered on your machine or CI runner with
[Mermaid CLI](https://github.com/mermaid-js/mermaid-cli) (`mmdc`) instead of
mermaid.ink, so they don't depend on a third-party service and their source
never leaves the build.

Add Mermaid CLI to the site's `package.json` so builds use a reproducible
version:

```json
{
  "devDependencies": {
    "@mermaid-js/mermaid-cli": "^11.16.0"
  }
}
```

Install it from `package-lock.json`, or generate/update the lock file when one
does not exist:

```sh
npm ci
# or: npm install
```

Jekyll Spaceship uses the site's own `node_modules/.bin/mmdc` first, then an
`mmdc` found on `PATH` (for example after
`npm install --global @mermaid-js/mermaid-cli`).

Then enable local rendering in `_config.yml`:

```yaml
jekyll-spaceship:
  mermaid:
    mode: pre-build
```

Two local output modes are available:

| Mode | Output |
|------|--------|
| `pre-build` | Writes each diagram to an SVG file under `svg_dir` (default `assets/mermaid`) and links it with an `<img>` element. |
| `pre-build-inline` | Embeds the complete `<svg>` element directly in the page. |

The diagram's `config` is passed to Mermaid CLI as its configuration file, and
each diagram gets its own SVG id, so several inline diagrams on one page keep
their own styles. Rendered SVGs are kept in the build cache, so a diagram is
only rendered again when its code, `config` or `mmdc_args` change.

If `mmdc` is not installed or fails, a warning is logged and the diagram falls
back to `pre-fetch`, then to the configured URL: a missing `mmdc` never breaks
the build.

Mermaid CLI is stopped, with the browser it started, when it takes longer than
`mmdc_timeout` seconds (60) for a diagram; the diagram then falls back the
same way.

To make sure no diagram ever leaves the build, set `server_fallback: false`:
a diagram Mermaid CLI can't render is then shown as its source, in a
` ```mermaid ` code block, with a warning, and nothing is sent to mermaid.ink.

```yaml
jekyll-spaceship:
  mermaid:
    mode: pre-build
    server_fallback: false
```

##### GitHub Actions example

This example uses Ubuntu 24.04 package names. Keep the package list aligned
with the Linux image used by your workflow.

```yaml
name: Build Jekyll site

on:
  push:
  pull_request:

jobs:
  build:
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@v4

      - uses: ruby/setup-ruby@v1
        with:
          ruby-version: '3.3'
          bundler-cache: true

      - uses: actions/setup-node@v4
        with:
          node-version: '20'
          cache: npm

      - name: Install Chrome runtime libraries
        run: |
          sudo apt-get update
          sudo apt-get install -y \
            libasound2t64 libatk-bridge2.0-0 libatk1.0-0 libcups2 \
            libdrm2 libgbm1 libgtk-3-0 libnss3 libx11-xcb1 \
            libxcomposite1 libxdamage1 libxfixes3 libxkbcommon0 libxrandr2

      - name: Install Mermaid CLI
        run: |
          npm ci
          # Optional if the npm install did not download a compatible browser:
          npx puppeteer browsers install chrome

      - name: Build site
        run: bundle exec jekyll build
```

##### Passing extra `mmdc` arguments

Use `mmdc_args` to pass additional Mermaid CLI arguments without a wrapper
script in either local mode. For example, to select a Puppeteer configuration
file while generating linked SVG files:

```yaml
jekyll-spaceship:
  mermaid:
    mode: pre-build
    mmdc_args:
      - --puppeteerConfigFile
      - .github/puppeteer-config.json
```

A failed local command still follows the normal local mode → `pre-fetch` →
configured URL fallback chain, unless `server_fallback` is `false`.

##### Troubleshooting local rendering

###### `mmdc not found`

Run `npm ci` or `npm install` in the site's source directory after adding
`@mermaid-js/mermaid-cli` to its development dependencies. For a global
installation, verify that `mmdc --version` works in the same shell that runs
`bundle exec jekyll build`.

###### `Puppeteer cannot launch headless Chrome`

Mermaid CLI uses Puppeteer and Chrome. Linux runners and containers must have
Chrome's shared-library dependencies installed. Consult the
[Puppeteer troubleshooting guide](https://pptr.dev/troubleshooting) for the
package list matching your Linux distribution. If Chrome itself is missing,
`npx puppeteer browsers install chrome` can install a compatible browser.

###### Chrome sandbox errors in CI

Some restricted CI/container environments cannot use Chrome's sandbox. Create
`puppeteer-config.json` only when the runner requires this workaround:

```json
{
  "args": ["--no-sandbox", "--disable-setuid-sandbox"]
}
```

Then pass it through `mmdc_args` as shown above. Mermaid CLI receives it as
`--puppeteerConfigFile .github/puppeteer-config.json`. Disabling Chrome's
sandbox reduces isolation, so use these flags only on trusted, isolated CI
runners where sandboxing is unavailable.

<!-- #endregion mermaid -->

### 5. Media Usage
<!-- #region media -->

How often did you find yourself googling "**How to embed a video/audio in markdown?**"

While its not possible to embed a video/audio in markdown, the best and easiest
way is to extract a frame from the video/audio. To add videos/audios to your
markdown files easier I developped this tool for you, and it will parse the
video/audio link inside the image block automatically.

**For now, these media links parsing are provided:**

- Youtube
- Vimeo
- DailyMotion
- Spotify
- SoundCloud
- GitHub Gist
- CodePen
- CodeSandbox
- Loom
- Bilibili
- asciinema
- General Video ( mp4 | avi | ogg | ogv | webm | 3gp | flv | mov ... )
- General Audio ( mp3 | wav | ogg | mid | midi | aac | wma ... )

There are two ways to embed a video/audio in your Jekyll blog page:

Inline-style:

```markdown
![]({media-link})
```

Reference-style:

```markdown
![][{reference}]

[{reference}]: {media-link}
```

For configuring media attributes (e.g, width, height), just adding query string to
the link as below:

```markdown
![](https://www.youtube.com/watch?v=Ptk_1Dc2iPY?width=800&height=500)

![](https://www.dailymotion.com/video/x7tfyq3?width=100%&height=400&autoplay=1)
```

These options set up the element and are not sent with the link:

| Option | Applies to |
| ------ | ---------- |
| `id`, `class`, `style` | every embed (the `<div>` around a script embed) |
| `width`, `height` | players and videos (pixels become attributes, other units the style) |
| `allow` | players: `autoplay`, `encrypted-media`, `picture-in-picture`, `fullscreen`, `clipboard-write`, `web-share`, `accelerometer` and `gyroscope`; other features are dropped with a warning |
| `autoplay`, `loop` | videos and audios; players get them as their own parameters (see below for autoplay) |
| `hidden` | audios |
| `poster` | videos |

Other parameters, such as a start time (`t`, `start`) or a playlist
(`list`), go to the provider. The same media twice on a page gets the ids
`media-{id}`, `media-{id}-2`...; an `id` given in the link is kept as is.

A player's `title`, which screen readers announce, is the image title, else
its alt text, else the provider's name (e.g. "YouTube video"). Players have
no border (`border: 0` in their style); `frameborder=1` keeps the browser's
border. Hosts and file extensions match in any case, and a file link must
be `http(s)`, protocol-relative or a path: other schemes stay images. A path
with spaces or non-ASCII characters is escaped. A script embed inside a
sentence splits the paragraph, so the embed sits between two paragraphs.

**Privacy and loading.** With `privacy: true` (the default), YouTube players
come from `www.youtube-nocookie.com`, YouTube's
[privacy-enhanced mode](https://support.google.com/youtube/answer/171780),
which stores no cookies until the video is played, and Vimeo players get
`dnt=1` (do not track). `privacy: false` embeds from `www.youtube.com` and
without `dnt`. With `loading: lazy` (the default), players have
`loading="lazy"`, so they load when scrolled to, and videos and audios
`preload="metadata"`; `loading: eager` leaves both to the browser.

```yml
jekyll-spaceship:
  media-processor:
    privacy: false
    loading: eager
```

**Autoplay.** Browsers only start a video by itself when it is muted: with
`autoplay`, a video is `muted`, and a video player is muted with its own
parameter (`mute=1`, or `muted=1` for Vimeo and Bilibili) and allowed
`autoplay`. `autoplay=0` (or `false`) leaves the player alone. A `hidden`
audio doesn't autoplay, since it could not be stopped; the processor warns
and drops `autoplay`.

**Fallback link.** Every player and script embed is followed by a
`<noscript>` link to the media as written, named after its title or alt text,
for readers without JavaScript. In feeds, players and script embeds become
that link. What the processor makes is marked with
`data-spaceship-media="<the link as written>"`.

<!-- #region csp-media -->

**Click-to-load (facade).** With `facade: true`, a YouTube video shows as a
button with its thumbnail (`i.ytimg.com/vi/{id}/hqdefault.jpg`), and the
player, kept in a `<template>`, replaces it on click and starts playing:
nothing is loaded from YouTube until then. The button is keyboard
accessible, and the fallback link stays. A video with `autoplay` keeps its
player. Pages with a facade get an inline
`<script data-spaceship="media">`, the same on every page, which a
`Content-Security-Policy` can allow by its hash:
`'sha256-Jv1vqSWwLyzXCWEJ+ow4tT5/SAi99KxQ+YP3eVQmhmc='`.

<!-- #endregion csp-media -->

```yml
jekyll-spaceship:
  media-processor:
    facade: true
```

#### Youtube Usage

```markdown
![](https://www.youtube.com/watch?v=Ptk_1Dc2iPY)

![](//www.youtube.com/watch?v=Ptk_1Dc2iPY?width=800&height=500)
```

Shorts, live videos and playlists embed too; a video in a playlist keeps
its list. A start time (`t` or `start`) given as `42`, `42s` or `1m2s`
becomes `start` in seconds:

```markdown
![](https://www.youtube.com/shorts/Ptk_1Dc2iPY)

![](https://www.youtube.com/live/Ptk_1Dc2iPY)

![](https://www.youtube.com/playlist?list=PLx0sYbCqOb8TBPRdmBHs5Iftvv9TPboYG)

![](https://www.youtube.com/watch?v=Ptk_1Dc2iPY&list=PLx0sYbCqOb8TBPRdmBHs5Iftvv9TPboYG)

![](https://youtu.be/Ptk_1Dc2iPY?t=1m2s)
```

A `youtube-nocookie.com` link keeps that domain, even with `privacy: false`:

```markdown
![](https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY)
```

#### Vimeo Usage

```markdown
![](https://vimeo.com/263856289)

![](https://vimeo.com/263856289?width=500&height=320)
```

An unlisted video's link holds its hash, which the player keeps. Player,
channel and group links embed too:

```markdown
![](https://vimeo.com/263856289/abcdef1234)

![](https://player.vimeo.com/video/263856289)

![](https://vimeo.com/channels/staffpicks/263856289)

![](https://vimeo.com/groups/shortfilms/videos/263856289)
```

#### DailyMotion Usage

```markdown
![](https://www.dailymotion.com/video/x7tfyq3)

![](https://dai.ly/x7tgcev?width=100%&height=400)
```

#### Spotify Usage

```markdown
![](http://open.spotify.com/track/4Dg5moVCTqxAb7Wr8Dq2T5)
```

Albums, playlists, shows and artists embed too, also from localized links
(`open.spotify.com/intl-de/...`); the `si` tracking parameter is dropped:

```markdown
![](https://open.spotify.com/album/4aawyAB9vmqN3uQ7FjRGTy?si=abc)
```

<image width="600" src="https://user-images.githubusercontent.com/9413601/89762618-5d11b000-db23-11ea-81db-35cc3682b234.png">

#### Spotify Podcast Usage

```markdown
![](https://open.spotify.com/episode/31AxcwYdjsFtStds5JVWbT)
```

<image width="600" src="https://user-images.githubusercontent.com/9413601/133599796-1d213033-8184-4059-9ec2-5415e50c94dc.png">


#### SoundCloud Usage

```markdown
![](https://soundcloud.com/aviciiofficial/preview-avicii-vs-lenny)
```

The player is given the track (or set) link, so nothing is fetched while
building.

<image width="600" src="https://user-images.githubusercontent.com/9413601/89762969-1c666680-db24-11ea-97e3-4340f7fac7ac.png">

#### GitHub Gist Usage

The gist is embedded with its script. Add `file` to show one file only.
`id`, `class` and `style` apply to the `<div>` around the script.

```markdown
![](https://gist.github.com/octocat/6cad326836d38bd3a7ae)

![](https://gist.github.com/octocat/6cad326836d38bd3a7ae?file=hello_world.rb)
```

#### CodePen Usage

The pen opens on its result tab; set `default-tab` (e.g. `html,result`) to
change that.

```markdown
![](https://codepen.io/chriscoyier/pen/gfdDu)

![](https://codepen.io/chriscoyier/pen/gfdDu?default-tab=html,result&height=500)
```

#### CodeSandbox Usage

```markdown
![](https://codesandbox.io/s/new)

![](https://codesandbox.io/p/sandbox/new?height=500)
```

#### Loom Usage

```markdown
![](https://www.loom.com/share/0281766fa2d04bb788eaf19e65135184)
```

#### Bilibili Usage

```markdown
![](https://www.bilibili.com/video/BV1GJ411x7h7)

![](https://www.bilibili.com/video/BV1GJ411x7h7?autoplay=0&height=500)

![](https://www.bilibili.com/video/av170001)
```

#### asciinema Usage

The recording is embedded with the asciinema player script. `id`, `class`
and `style` apply to the `<div>` around the script.

```markdown
![](https://asciinema.org/a/335480)
```

#### General Video Usage

```markdown
![](//www.html5rocks.com/en/tutorials/video/basics/devstories.webm)

![](//techslides.com/demos/sample-videos/small.ogv?loop=1)

![](//techslides.com/demos/sample-videos/small.mp4?width=400)
```

`width` and `height` size the `<video>`; they are not sent with the video's
URL.

To show an image before the video plays, give its URL in the `poster`
parameter. It becomes the `poster` attribute of the `<video>` and is not
sent with the video's URL. A poster URL holding `?` or `&` must be
URL-encoded.

```markdown
![](/assets/videos/demo.mp4?poster=/assets/images/demo.jpg)

![]({{ "/assets/videos/demo.mp4" | relative_url }}?poster={{ "/assets/images/demo.jpg" | relative_url }})
```

#### General Audio Usage

```markdown
![](//www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3)

![](//www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3?autoplay=1&loop=1)
```

<image width="300" src="https://user-images.githubusercontent.com/9413601/89762143-68181080-db22-11ea-8467-e8b2a8a96ae5.png">

<!-- #endregion media -->

### 6. Hybrid HTML with Markdown
<!-- #region markdown-in-html -->

As markdown is not only a lightweight markup language with plain-text-formatting syntax, but also an easy-to-read and easy-to-write plain text format, so writing a hybrid HTML with markdown is an awesome choice.

It's easy to write markdown inside HTML:

```html
<script type="text/markdown">
# Hybrid HTML with Markdown is a not bad choice ^\_^

## Table Usage

| :        Fruits \|\| Food       : |||
| :--------- | :-------- | :--------  |
| Apple      | : Apple : | Apple      \
| Banana     |   Banana  | Banana     \
| Orange     |   Orange  | Orange     |
| :   Rowspan is 4    : || How's it?  |
|^^    A. Peach         ||   1. Fine :|
|^^    B. Orange        ||^^ 2. Bad   |
|^^    C. Banana        ||  It's OK!  |

## PlantUML Usage

@startuml
Bob -> Alice : hello
@enduml

## Video Usage

![](https://www.youtube.com/watch?v=Ptk_1Dc2iPY)
</script>
```

To write Markdown inside other HTML blocks, such as a collapsible
`<details>`, add Kramdown's `markdown="1"` attribute. Without it, Kramdown
leaves the block's content as raw text:

````markdown
<details markdown="1">
<summary>Show</summary>

## Header

```cpp
int main() { return 0; }
```

</details>
````

<!-- #endregion markdown-in-html -->

### 7. Markdown Polyfill
<!-- #region polyfill -->

It allows us to polyfill features for extending markdown syntax.

**For now, these polyfill features are provided:**

- Escape ordered list
- Highlight text with `==text==`

#### 7.1 Escape Ordered List

A backslash before the number keeps a line from starting an ordered list, so
the number is shown as written:

```markdown
Normal:

1. List item Apple.
3. List item Banana.
10. List item Cafe.

Escaped:

\1. List item Apple.

\3. List item Banana.

\10. List item Cafe.
```

Code above would be parsed as:

```html
<p>Normal:</p>
<ol>
  <li>List item Apple.</li>
  <li>List item Banana.</li>
  <li>List item Cafe.</li>
</ol>
<p>Escaped:</p>
<p>1. List item Apple.</p>
<p>3. List item Banana.</p>
<p>10. List item Cafe.</p>
```

Escaped lines are text, so lines that follow each other make one paragraph,
as any text does; separate them with blank lines, as above, to keep them
apart.

`\1.` becomes Kramdown's own escape `1\.`. We recommend writing `1\.`
yourself: it does the same and works without this plugin too. The backslash
is only taken away at the start of a line (after indentation, `>` or a
bullet), before a space or the end of the line: `C:\dir\2.txt` and `\1.foo`
stay as they are, and so does code.

#### 7.2 Highlight

Wrap text in `==` to highlight it, as in Typora, Obsidian and other editors:

```markdown
Remember: ==the meeting moved to Friday==, and ==**bring** the [slides](/slides)==.
```

Code above would be parsed as:

```html
<p>Remember: <mark>the meeting moved to Friday</mark>, and <mark><strong>bring</strong> the <a href="/slides">slides</a></mark>.</p>
```

The markers must touch the highlighted text (`a == b == c` stays as it is),
and a highlight stays within one paragraph. Code (`` `a==b` ``, fenced and
indented blocks, `<code>` and `<pre>`) and math (`$a==b$`, `$$...$$`,
`\(...\)`, `\[...\]`, as [MathJax](#22-how-to-use) takes it) are never
highlighted, and a highlight can't start or end inside them. Write `\==` for two equals signs that shouldn't start
or end a highlight; in code, alt text, link titles and html attributes,
`\==` is left as it is. Browsers show `<mark>` with a yellow background;
style it with CSS as you like.

To turn it off:

```yaml
jekyll-spaceship:
  polyfill:
    highlight: false
```

<!-- #endregion polyfill -->

### 8. Emoji Usage
<!-- #region emoji -->
GitHub-flavored emoji names would allow emojifying content such as: it's raining :cat:s and :dog:s!

In any page or post, use emoji as you would normally, e.g.

```
I give this plugin two :+1:!
```

**Code above would be parsed as:**

I give this plugin two :+1:!

Each shortcode becomes its Unicode character, drawn by the reader's own
emoji font, with an accessible name:

```html
<span class="emoji" role="img" aria-label="thumbs up">👍</span>
```

Nothing is loaded from another site, so pages need no extra permission in a
Content Security Policy (`img-src`) and readers' browsers make no request to
an emoji CDN.

A shortcode is only replaced where it starts a word: `key:x:y`, `12:30:00`,
`std::one::two` and `Hello:smile:world` stay as they are, while
`:+1::smile:`, `:cat:s` and `中文:smile:中文` work. Emoji are never replaced
in `code`, `pre`, `kbd` and `samp` elements, in math (`$…$`, `$$…$$`,
`\(…\)`, `\[…\]`, as [MathJax](#22-how-to-use) takes it), in scripts,
styles and attributes.

To write a shortcode as text, escape it with a backslash: `\:smile:` shows
`:smile:`.

In feeds, emoji are their characters, since feed readers often block remote
images.

#### 8.1 Emoji Customizing

To render emoji as images, as GitHub does, set `format` to `image` in your
`_config.yml` file (images were the default before):

```yml
jekyll-spaceship:
  emoji:
    format: image
```

Each shortcode then becomes an image sized to the text, which works without
JavaScript:

```html
<img class="emoji" src="https://github.githubassets.com/images/icons/emoji/unicode/1f44d.png"
  alt="👍" title=":+1:" width="20" height="20" loading="lazy" decoding="async"
  style="height: 1em; width: auto; vertical-align: -0.1em;">
```

The images are served from the GitHub.com CDN by default, so readers'
browsers request them from github.githubassets.com, and a Content Security
Policy has to allow that host in `img-src`. If you'd like to serve emoji
images locally, or use a custom emoji source, set `src`:

```yml
jekyll-spaceship:
  emoji:
    format: image
    src: "/assets/images/emoji"
```

`src` is only used for images. Emoji that have no Unicode character, such as
custom images of the emoji set, are images in both formats.

See the [Gemoji](https://github.com/github/gemoji) documentation for generating image files.

To leave more of the page alone, add CSS selectors with `exclude`; `code`,
`pre`, `kbd`, `samp` and code block titles are always skipped:

```yml
jekyll-spaceship:
  emoji:
    exclude: '.no-emoji, blockquote'
```

<!-- #endregion emoji -->

### 9. Modifying Element Usage
<!-- #region element -->

It allows us to modify elements via `CSS3 selectors`. Through it you can easily
modify the attributes of an element tag, replace the children nodes and so on, 
it's very flexible, but here is example usage for modifying a document:

```yml
# Here is a comprehensive example
jekyll-spaceship:
  element:
    css:
      - a.old: '<em>Gone</em>'                 # Replace all `a.old` tags (String Style)
      - ['a.link1', 'a.link2']:                # Modify all `a.link1`, `a.link2` tags (Hash Style)
          props:                               # Set element properties
            title: Good link                   # Add a title attribute
            href: ['(^.*$)', '\0?a=123']       # Add query string to href attribute by regex pattern
            style:                             # Add style attribute (Hash Style)
              color: red
              font-size: '1.2em'
            download: true                     # Add a boolean attribute (false removes it)
      - div.box:                               # Modify all `div.box` tags
          name: section                        # Replace element tag name
          children:                            # Add children to the element
            -                                  # Empty item for the existing children: first, so
                                               #   the new ones are added after them
            - "<span>Google</span>"            # First child node (String Style)
            - name: span                       # Second child node (Hash Style)
              props:
                prop1: "1"                     # Custom property1
                prop2: "2"                     # Custom property2
                prop3: "3"                     # Custom property3
              children:                        # Add nested children nodes
                - "<span>Jekyll</span>"        # First child node (String Style)
                - name: span                   # Second child node (Hash Style)
                  props:                       # Add attributes to child node (Hash Style)
                    prop1: "a"
                    prop2: "b"
                    prop3: "c"
                  children: "<b>Yap!</b>"      # Add children nodes (String Style)
      - table:                                 # Wrap all `table` tags in a new element
          wrap:                                # The wrapper (Hash Style, or HTML String
            name: div                          #   Style, e.g. '<div class="x"></div>')
            props:
              class: table-wrapper
      - a.link: '<a href="//t.com">Link</a>'   # Replace all `a.link` tags (String Style)
      - 'h1#title':                            # Replace `h1#title` tags (Hash Style)
          children: I'm a title!               # Replace inner html to new text
```

Props set an attribute to the value given. `true` sets a boolean attribute
(`disabled: true` gives `disabled`), while `false` or an empty value removes
the attribute. A `[pattern, replacement]` pair rewrites the current value (an
empty string if there is none) with a regular expression, and a mapping is
joined into a `style` string. Created children take props the same way.

In a `children` list, one empty item (`-`) stands for the element's existing
children: first, the new children are added after them; last, before them; in
the middle, around them. Without an empty item, the new children replace the
existing ones. Only one empty item is used: further ones are ignored, with a
warning. `children` with no value empties the element. Void elements (`img`,
`br`, `input`, `meta` and so on) can't have children.

#### How rules apply

Rules run in the order they are listed, and each one sees the page as the rules
before it left it: an element replaced or renamed by one rule is no longer
matched by the selectors of the next. Strings, in rules and in `children`, are
raw HTML inserted as they are, so only use rules from the site's own config.
Rules apply to the whole rendered page, including `<head>`, the layout, elements
in code blocks written as raw HTML (`<pre><code>...`), and feed entries.

Invalid selectors and regular expressions stop the build with an error naming
the rule; rules that would do nothing, such as a selector without a value or a
child without a `name`, are skipped with a warning.

#### Example 1

Opens external links in a new tab, with `rel="noopener noreferrer"`, and adds
an `ext-link` class to them. Links whose `href` starts with `http` (`http://`
and `https://`) count as external, including absolute links to your own site.

```yml
jekyll-spaceship:
  element:
    css:
      - a[href^="http"]:                       # All `a` tags linking to an http(s) URL
          props:
            class: ['(^.*$)', '\0 ext-link']   # Add `ext-link` to class by regex pattern
            target: _blank                     # Replace `target` value to `_blank`
            rel: noopener noreferrer           # Replace `rel` value to `noopener noreferrer`
```

#### Example 2

Automatically adds `loading="lazy"` to `img` and `iframe` tags to natively load lazily.
[Browser support](https://caniuse.com/#feat=loading-lazy-attr) is growing. If a browser does not support the `loading` attribute, it will load the resource just like it would normally.

```yml
jekyll-spaceship:
  element:
    css:
      - img, iframe:                           # All `img` and `iframe` tags
          props:                               #
            loading: lazy                      # Replace `loading` value to `lazy`
```

In case you want to prevent loading some images lazily, give them a class,
e.g. `eager`, and set `loading="eager"` in a later rule. This might be useful
to prevent flickering of images during navigation (e.g. the site's logo).

```yml
jekyll-spaceship:
  element:
    css:
      - img, iframe:                           # All `img` and `iframe` tags
          props:                               #
            loading: lazy                      # Replace `loading` value to `lazy`
      - img.eager:                             # Then `img` tags with the `eager` class
          props:                               #
            loading: eager                     # Replace `loading` value to `eager`
```

There are three options when using this method to lazy load images. Here are the supported values for the loading attribute:

- auto: Default lazy-loading behavior of the browser, which is the same as not including the attribute.
- lazy: Defer loading of the resource until it reaches a calculated distance from the viewport.
- eager: Load the resource immediately, regardless of where it’s located on the page.

#### Example 3

Wraps tables in a scrolling container, so wide tables scroll horizontally
instead of overflowing the page (`overflow-x` has no effect on a `<table>`
itself).

```yml
jekyll-spaceship:
  element:
    css:
      - table:                                 # Wrap all `table` tags
          wrap:                                # in <div class="table-scroll" ...>
            name: div
            props:
              class: table-scroll
              style:
                overflow-x: auto
```

`wrap` is applied after `name`, `props` and `children`, and each matched
element gets its own wrapper.

<!-- #endregion element -->

### 10. Search Index Usage
<!-- #region search -->

The search processor writes a JSON index of your posts (and, if you like,
other collections and pages) into the built site,
for a client-side search box (for example with [Lunr](https://lunrjs.com/) or
[Fuse.js](https://www.fusejs.io/)). It is not enabled by default: add
`search` to the processors you use.

```yml
jekyll-spaceship:
  processors:
    - defaults
    - search
  search:
    filename: elastic-search.json             # written to the site root
    fields: [title, date, categories, tags]   # front matter to publish
    content_limit: 0                          # characters of content per post, 0 = all
    collections: [posts]                      # collections to index, in this order
    pages: false                              # true to index html pages too
```

Each post becomes one entry: its `url` (including `baseurl`), its rendered
`content` as plain text, and the listed front matter `fields`. Front matter
that is not listed is never published. Dates are written in ISO 8601. The
text of `<script>`, `<style>`, `<noscript>` and `<template>` elements is
left out. Despite its default name, the file is a plain JSON array, not an
Elasticsearch bulk file.

To index a documentation site, list its collections and turn on `pages`.
Only collections with `output: true` are indexed, since only they have
URLs; pages are the ones written as HTML, sorted by URL.

```yml
collections:
  docs:
    output: true
jekyll-spaceship:
  search:
    collections: [docs, posts]
    pages: true
```

The index holds the full text of every post, so it grows with your site. To
keep it small, set `content_limit`: each post's content is cut to at most that
many characters, at the end of a word.

```json
[
  {
    "url": "/blog/2024/01/01/hello.html",
    "content": "Hello world, see the docs.",
    "title": "Hello",
    "date": "2024-01-01T00:00:00+00:00",
    "categories": [],
    "tags": ["intro", "news"]
  }
]
```

Drafts are left out, even with `--drafts`. To leave a post, document or
page out, add `search: false` to its front matter. With `pages: true`, do
this for pages that only list other pages, such as a paginated home page
(its other pages follow it) or `404.html`.

<!-- #endregion search -->

### 11. GitHub Alerts Usage
<!-- #region alert -->

[GitHub alerts](https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/basic-writing-and-formatting-syntax#alerts)
are blockquotes whose first line is `[!NOTE]`, `[!TIP]`, `[!IMPORTANT]`,
`[!WARNING]` or `[!CAUTION]`. Markdown written for GitHub, such as a README,
renders the same on your site:

```markdown
> [!NOTE]
> Useful information that users should know, even when skimming content.

> [!TIP]
> Helpful advice for doing things better or more easily.

> [!IMPORTANT]
> Key information users need to know to achieve their goal.

> [!WARNING]
> Urgent info that needs immediate user attention to avoid problems.

> [!CAUTION]
> Advises about risks or negative outcomes of certain actions.
```

Each alert gets GitHub's markup, an icon from [Octicons](https://primer.style/octicons/)
and a title:

```html
<div class="markdown-alert markdown-alert-warning">
<p class="markdown-alert-title"><svg class="octicon octicon-alert" …></svg>Warning</p>
<p>Urgent info that needs immediate user attention to avoid problems.</p>
</div>
```

The marker must start the quote's first line, in any case. As on GitHub, a
marker with nothing after it leaves the quote as it is, and so do unknown
types and markers that do not start the quote. An alert can hold any
Markdown, and an id or class set on the quote with `{: #id .class}` is kept.

Pages with alerts get a small stylesheet with GitHub's colours, for light
and dark mode. It comes before your own stylesheets, so your CSS overrides
it; the colour of each type is the `--markdown-alert-color` variable.
Change the titles (for example to translate them), the class or turn the
stylesheet off:

```yaml
jekyll-spaceship:
  alert:
    css: true             # false to style alerts yourself
    class: markdown-alert # class prefix: markdown-alert-note, -title, ...
    titles:
      note: Note
      tip: Tip
      important: Important
      warning: Warning
      caution: Caution
      abstract: Abstract
      info: Info
      todo: Todo
      success: Success
      question: Question
      failure: Failure
      danger: Danger
      bug: Bug
      example: Example
      quote: Quote
```

The extensions below follow [Obsidian's callouts](https://help.obsidian.md/callouts),
so notes written in Obsidian render on your site too.

#### 11.1 Custom Titles

Text after the marker, on the same line, replaces the default title. It
may hold inline Markdown; without a body, the alert is only its title:

```markdown
> [!TIP] Use the *cache*
> Builds are faster with `cache: true`.

> [!INFO] A title-only alert
```

```html
<div class="markdown-alert markdown-alert-tip">
<p class="markdown-alert-title"><svg class="octicon octicon-light-bulb" …></svg><span>Use the <em>cache</em></span></p>
<p>Builds are faster with <code>cache: true</code>.</p>
</div>
```

#### 11.2 Foldable Alerts

A `-` right after the marker makes the alert foldable and folded, a `+`
foldable and open. It becomes a `<details>` element with the title as its
`<summary>`, so it needs no JavaScript:

```markdown
> [!FAQ]- Why is it folded?
> Because of the `-` after the type; `+` starts it open.

> [!NOTE]+
> Open, with the default title.
```

```html
<details class="markdown-alert markdown-alert-question">
<summary class="markdown-alert-title"><svg class="octicon octicon-question" …></svg><span>Why is it folded?</span></summary>
<p>Because of the <code>-</code> after the type; <code>+</code> starts it open.</p>
</details>
```

#### 11.3 Callout Types

Besides GitHub's five types, these types and aliases work, in any case.
The class always names the type, so `> [!FAQ]` gets
`markdown-alert-question`:

| Type | Aliases | Icon | Colour |
|------|---------|------|--------|
| `note` | | `info` | blue |
| `tip` | `hint` | `light-bulb` | green |
| `important` | | `report` | purple |
| `warning` | `attention` | `alert` | yellow |
| `caution` | | `stop` | red |
| `abstract` | `summary`, `tldr` | `note` | cyan |
| `info` | | `info` | blue |
| `todo` | | `tasklist` | blue |
| `success` | `check`, `done` | `check-circle` | green |
| `question` | `help`, `faq` | `question` | orange |
| `failure` | `fail`, `missing` | `x` | red |
| `danger` | `error` | `zap` | red |
| `bug` | | `bug` | red |
| `example` | | `list-unordered` | purple |
| `quote` | `cite` | `quote` | grey |

Unlike Obsidian, `important` and `caution` stay GitHub's own types rather
than aliases of `tip` and `warning`.

<!-- #endregion alert -->

### 12. Link Check Usage
<!-- #region link-check -->

Jekyll does not tell you when a link is broken. The link check processor
looks at every page once the whole site is rendered and reports each link
into your site that points nowhere: a page or file that doesn't exist, or a
`#anchor` that no element on the target page has as its `id` (or as the
`name` of an `<a>`). It is not enabled by default, since it reads every
page: add `link-check` to the processors you use.

```yml
jekyll-spaceship:
  processors:
    - defaults
    - link-check
  link-check:
    fail: false    # true to stop the build after reporting, e.g. in CI
    exclude: []    # regular expressions; links matching one are skipped
    anchors: true  # false to skip checking #anchors
    images: true   # false to skip img, source, video and audio sources
```

A broken link is reported as a warning with the file it is in:

```
Jekyll Spaceship: [LinkCheckProcessor] _posts/2024-01-01-hello.md: /docs/setup.html#install — no element with id "install"
Jekyll Spaceship: [LinkCheckProcessor] about.md: /blog/team.html — no such page or file
Jekyll Spaceship: [LinkCheckProcessor] index.md: /docs/setup.html — not under baseurl "/blog"
Jekyll Spaceship: [LinkCheckProcessor] 3 broken links found
```

What is checked:

- Links of `<a href>` and, unless `images: false`, sources of `<img>`,
  `<source>`, `<video>` and `<audio>`.
- Root-relative links (`/docs/`), relative links (`../setup.html`, resolved
  against the page's url), anchors on the same page (`#install`), and
  absolute links to your own site's `url` (`https://example.com/docs/`).
- Paths are found the way `jekyll serve` and GitHub Pages serve them:
  `/docs/` and `/docs` find `docs/index.html`, `/about` finds `about.html`.
- With a `baseurl`, links must include it: `/docs/` is reported on a site
  whose `baseurl` is `/blog`, since it would point outside the site.
- Encoded links are decoded first, so `/my%20page.html#caf%C3%A9` finds
  `my page.html` and the id `café`. `#top` is always fine, as browsers
  scroll to the top for it.

Links to other sites are never requested, and links with another scheme
(`mailto:`, `tel:`, `javascript:`, `data:`) are skipped. Use `exclude` for
links to files that something other than Jekyll puts in the site, or to
anchors that a script adds in the browser:

```yml
jekyll-spaceship:
  link-check:
    exclude:
      - '^/api/'       # generated after the build
      - '#comment-'    # added by the comments script
```

Pages that turn the plugin off in their front matter
(`jekyll-spaceship: false`) are not checked, though links to them are.

<!-- #endregion link-check -->

### 13. Code Block Titles
<!-- #region code -->

Label a code block with its file name, as MkDocs and Docusaurus do, by adding
`title="…"` (or `title='…'`) to the fence line, after the language if there is
one:

````markdown
```yaml title="_config.yml"
plugins:
  - jekyll-spaceship
```
````

The block is wrapped in a figure with the title as its caption; the code is
highlighted as before:

```html
<figure class="code-block">
<figcaption class="code-title">_config.yml</figcaption>
<div class="language-yaml highlighter-rouge">…</div>
</figure>
```

It works for backtick and tilde fences, with or without a language, in lists,
blockquotes and HTML blocks with `markdown="1"`. A fence gets a title only
where Kramdown reads it as a fence: the title must be the only thing on the
fence line besides the language. A fence line with more on it, such as
`` ```ruby title="a.rb" linenos `` or a second `title=`, is left exactly as
it is, and so are title examples inside another fence, in indented code, in
HTML comments and in HTML blocks Kramdown doesn't read as Markdown. An empty
title (`title=""`) is taken out and adds no title bar. Code blocks without a
title are left exactly as they are.

The title is plain text, escaped in the page: emoji shortcodes, math and
`==highlights==` in it are shown as written. The title bar is part of the
page's content, so feeds and `jsonify` output have it too; in the feed of
the feed processor it becomes a bold line. Titles need Kramdown, Jekyll's
default Markdown converter, and are not read from Liquid's
`{% highlight %}` tag. A title isn't supported on diagram fences
(`` ```mermaid! ``, `` ```plantuml! ``): it is left out of the diagram,
with a warning.

Pages with titled blocks get a small stylesheet, for light and dark mode. It
comes before your own stylesheets, so your CSS overrides it. Change the class
of the title bar or turn the stylesheet off:

```yaml
jekyll-spaceship:
  code:
    css: true          # false to style titles yourself
    class: code-title  # class of the title bar
```

<!-- #region csp-code -->

A class that isn't a class name (letters, digits, `-` and `_`, not starting
with a digit) is reported with a warning, and `code-title` is used instead.
The stylesheet is an inline `<style data-spaceship="code">`, the same on
every page, which a `Content-Security-Policy` can allow by its hash, with the
default class:
`'sha256-ELkuvRTzYXQ4WGBXkilSTi/59ajxXmbpgE65gcoL6rw='`.

<!-- #endregion csp-code -->

<!-- #endregion code -->

### 14. Content Tabs
<!-- #region tabs -->

Show the same content for several platforms or languages as tabs. The
syntax is the one of MkDocs ([pymdownx.tabbed](https://facelessuser.github.io/pymdown-extensions/extensions/tabbed/)),
so the Markdown stays readable elsewhere and pages can move between both:

````markdown
=== "macOS"

    ```sh
    brew install foo
    ```

=== "Linux"

    ```sh
    apt install foo
    ```
````

- A line `=== "Label"` starts a tab; its content is any Markdown (paragraphs,
  lists, code blocks, tables, other tabs...) indented four spaces, and ends
  at the first line that is not indented.
- Consecutive tabs, with only blank lines between them, form one group.
  `===! "Label"` starts a new group even right after another one, and
  `===+ "Label"` marks the tab shown first (else it is the first tab).
- Labels are plain text: HTML and Markdown in them are shown as written.
- Tabs can be used inside list items, indented as a whole with the item's
  content. Lines in code blocks, fenced code and Liquid `highlight` or `raw`
  blocks are never read as tabs, and text that is not a tab is unchanged.

Each group becomes radio inputs, labels and the tab contents, so tabs switch
without JavaScript and with the keyboard (arrow keys move between the tabs
of a group):

```html
<div class="tabbed" data-tabs="2">
<input type="radio" name="__tabbed_3f2a1c_1" id="__tabbed_3f2a1c_1_1" checked="checked">
<input type="radio" name="__tabbed_3f2a1c_1" id="__tabbed_3f2a1c_1_2">
<div class="tabbed-labels"><label for="__tabbed_3f2a1c_1_1">macOS</label><label for="__tabbed_3f2a1c_1_2">Linux</label></div>
<div class="tabbed-content">
<div class="tabbed-block">…</div>
<div class="tabbed-block">…</div>
</div>
</div>
```

The contents are rendered by Kramdown (Jekyll's default Markdown converter),
through its `markdown="1"` attribute. Pages with tabs get a small stylesheet,
for light and dark mode, before your own stylesheets, so your CSS overrides
it; the colours are the `--tabbed-accent` and `--tabbed-border` variables.
Change the class or turn the stylesheet off:

```yaml
jekyll-spaceship:
  tabs:
    css: true    # false to style tabs yourself
    class: tabbed # class prefix: tabbed-labels, -content, -block
```

<!-- #endregion tabs -->

### 15. GitHub References
<!-- #region github -->

On GitHub, `#123`, `owner/repo#45`, `@user` and commit SHAs become links.
The GitHub processor links them on your site too, for release notes,
changelogs and project blogs. It is not enabled by default: add
`github` to the processors you use.

```yml
repository: owner/repo            # read by the processor, as jekyll-github-metadata does
jekyll-spaceship:
  processors:
    - defaults
    - github
  github:
    repository: owner/repo        # optional, defaults to the site's `repository`
    base_url: https://github.com  # e.g. your GitHub Enterprise server
    issues: true                  # #123 and owner/repo#45
    mentions: true                # @user
    commits: true                 # SHAs and owner/repo@sha
```

| Text | Link |
| :--- | :--- |
| `#123` | `https://github.com/owner/repo/issues/123` (GitHub redirects to pull requests) |
| `jekyll/jekyll#45` | `https://github.com/jekyll/jekyll/issues/45` |
| `@octocat` | `https://github.com/octocat` |
| `a1b2c3d4e5…` (7 to 40 characters) | `https://github.com/owner/repo/commit/a1b2c3d4e5…`, shown as `a1b2c3d` |
| `jekyll/jekyll@a1b2c3d` | `https://github.com/jekyll/jekyll/commit/a1b2c3d` |

Issue and commit links get the class `github-reference`, mentions
`user-mention`, as on GitHub. Without a repository, `#123` and bare SHAs are
left as they are; `owner/repo#45`, `owner/repo@sha` and mentions are still
linked.

Only text is changed: never code, preformatted text, links, `kbd`, `samp`,
scripts, styles, SVG or math, nor attributes such as headings' ids. A
reference is not linked inside a word, path or address: `foo#12`, `#section`,
`#fff`, `me@example.com` and `path/@user` stay as they are. Mentions follow
GitHub's username rules (letters, digits and single inner hyphens, at most 39
characters). A bare SHA must be lowercase hexadecimal with at least one digit
and one letter, so plain numbers (`1234567`, `20240101`) and words written in
hex letters (`deadbeef`, `effaced`) are not taken for commits.

<!-- #endregion github -->

### 16. Heading Anchors
<!-- #region anchor -->

The anchor processor adds a link to each heading that has an id, as GitHub
does, so readers can copy a link to a section. Kramdown gives headings ids
by default. It is not enabled by default: add `anchor` to the
processors you use.

```yml
jekyll-spaceship:
  processors:
    - defaults
    - anchor
```

A heading such as `## Install` becomes:

```html
<h2 id="install">Install<a class="anchor" href="#install" aria-label="Link to Install">#</a></h2>
```

Headings without an id, and headings that already hold a link with the
anchor class, are left alone. Ids with spaces or non-ASCII characters are
percent-encoded in the link.

Pages with anchors get a small stylesheet: the link is hidden until the
heading is hovered or the link has keyboard focus, and always shown on
touch screens. It is hidden with `opacity`, so showing it moves nothing.
The stylesheet comes before your own stylesheets, so your CSS overrides it.
The options and their defaults:

```yml
jekyll-spaceship:
  anchor:
    css: true                # false to style the links yourself
    class: anchor            # class of the links
    symbol: '#'              # text of the links, e.g. '¶' or '🔗'
    position: after          # 'after' or 'before' the heading text
    levels: [2, 3, 4, 5, 6]  # heading levels to link
    exclude: []              # CSS selectors, e.g. ['.toc', '.no-anchor']
```

Headings matching a selector in `exclude`, or inside an element matching
one, get no link.

<!-- #endregion anchor -->

### 17. Kroki Diagrams
<!-- #region kroki -->

[Kroki](https://kroki.io) renders many diagram languages through one HTTP
API: Graphviz, D2, BPMN, Excalidraw, Vega and Vega-Lite, WaveDrom, Ditaa,
Nomnoml, Pikchr, Structurizr and more. The Kroki processor turns fenced code
blocks of these languages into diagrams. It is not enabled by default: add
`kroki` to the processors you use.

```yml
jekyll-spaceship:
  processors:
    - defaults
    - kroki
```

Then write a diagram in a code block named after its language:

````
```graphviz
digraph G {
  Hello -> World
}
```

```d2
server -> database: query
```
````

A block becomes an image of the diagram on the Kroki server:

```html
<img class="kroki" src="https://kroki.io/graphviz/svg/eNpLyUwvSizIUHBXqOZSUPBIzcnJV9C1UwjPL8pJ4aoFAJPYCVo=">
```

The diagram source is compressed with deflate and encoded in URL-safe
base64, as [Kroki expects](https://docs.kroki.io/kroki/setup/encode-diagram/).
`dot` blocks are sent as `graphviz`. Other code blocks are left alone;
PlantUML and Mermaid have their own processors (see above).

The options and their defaults:

```yml
jekyll-spaceship:
  kroki:
    mode: default            # or 'pre-fetch' to inline the SVG
    src: https://kroki.io    # e.g. your own Kroki server
    css:
      class: kroki
    languages:               # code block languages rendered with Kroki
      - graphviz
      - dot                  # sent as graphviz
      - d2
      - bpmn
      - bytefield
      - ditaa
      - erd
      - excalidraw
      - nomnoml
      - pikchr
      - structurizr
      - svgbob
      - symbolator
      - tikz
      - vega
      - vegalite
      - wavedrom
      - wireviz
      - blockdiag
      - seqdiag
      - actdiag
      - nwdiag
      - packetdiag
      - rackdiag
      - umlet
      - dbml
```

Set `languages` to the ones you write diagrams in, so a `dot` or `vega` code
block you want shown as code is left alone; a list replaces the default one.

With `mode: pre-fetch` each SVG is fetched while building and put into the
page as an `<svg>` element, so links in diagrams work and readers don't
depend on the Kroki server. Fetched diagrams are kept in the build cache. A
diagram Kroki can't render, or a server that can't be reached, is reported as
a warning and its code block is kept as it is; the build goes on.

<!-- #endregion kroki -->

### 18. Image Sizes and Lazy Loading
<!-- #region image -->

An image without `width` and `height` takes no space until it has loaded,
so the page jumps as images arrive (layout shift, part of Core Web Vitals).
Images far down a page are also loaded before anyone scrolls to them.

The image processor reads the size of your local images (PNG, GIF, JPEG,
WebP and SVG) at build time and sets `width` and `height` on their `<img>`
elements. It also adds `loading="lazy"` and `decoding="async"` to every image
after the first one, which is often at the top of the page. It is not
enabled by default: add `image` to the processors you use.

```yml
jekyll-spaceship:
  processors:
    - defaults
    - image
  image:
    sizes: true     # false to leave width and height alone
    lazy: true      # false to leave loading and decoding alone
    skip_first: 1   # images at the top of the page that load right away
    fetchpriority: false # true: fetchpriority="high" on the first of them
    exclude: []     # CSS selectors, e.g. ['.hero', '.no-lazy']
```

With `width` and `height` set, the browser reserves the space of an image
from its aspect ratio. If your theme's CSS limits the width of images (e.g.
`max-width: 100%`) but sets no `height: auto`, a scaled-down image keeps
its full height and looks squashed. Add this to your stylesheet if images
look distorted:

```css
img {
  max-width: 100%;
  height: auto;
}
```

An image is local when its source is a file your site publishes: a path
such as `/assets/photo.png` (with your `baseurl`), a path relative to the
page, or a full URL on your site's own `url`. Paths match the published
files exactly, upper and lower case included, as on most web servers; files
in `_` folders, excluded files and other unpublished files get no size.
Remote images get `loading` and `decoding` but no size, since nothing is
requested over the network. Files whose format is unknown are skipped.

With `fetchpriority: true`, the first image that loads right away gets
`fetchpriority="high"`, so the browser fetches it before other resources;
use it when that image is the largest one at the top of your pages (the
Largest Contentful Paint). An image that already has a `fetchpriority`
keeps it. A logo in your layout counts as the first image of every page:
add it to `exclude` and set `skip_first: 2`, so the image after it gets
the priority.

- When only one of `width` and `height` is set, the other is computed from
  the image's aspect ratio. Sizes and `loading`/`decoding` that are set are
  never changed.
- A `width` or `height` that is zero, negative or not a number is left as
  it is, and the other one is not computed.
- Images in `pre` and `code`, emoji images and images matching a selector of
  `exclude` (or inside an element matching one) are left alone. Images in a
  `<picture>` get no size, as its sources can have another aspect ratio.
- The thumbnails of media facades are left alone and not counted in
  `skip_first`: the media processor's `loading` option applies to them.
- JPEG photos turned by their Exif orientation (as phone cameras save
  them) get the size they are displayed at, width and height swapped.
- SVG sizes come from the `width` and `height` attributes of the `<svg>`
  element in pixels, otherwise from its `viewBox`. Comments, CDATA sections
  and the doctype are skipped.
- Sizes are cached by file and modification time. With the build cache,
  pages are processed again when an image of the site changes, and with
  `jekyll build --incremental` a page is built again when one of its images
  changes.

<!-- #endregion image -->

### 19. Figure Captions
<!-- #region figure -->

Kramdown has no image captions. An image with a title, alone in its
paragraph, becomes a figure whose caption is the title:

```markdown
![A cat asleep on a sofa](cat.png "My cat, Sunday afternoon")
```

```html
<figure class="figure">
<img src="cat.png" alt="A cat asleep on a sofa"><figcaption>My cat, Sunday afternoon</figcaption>
</figure>
```

A linked image alone in its paragraph (`[![alt](cat.png "Caption")](big.png)`)
becomes a figure too, with the link kept around the image. Inline images,
images without a title and paragraphs with several images are left as they
are, and so are emoji and media links, which become players. An id or class
set on the paragraph with `{: #id .class}` moves to the figure, and the
caption is plain text.

The options and their defaults:

```yaml
jekyll-spaceship:
  figure:
    class: figure     # class of the figures, '' for none
    keep_title: false # true to keep the title on the image too
    css: false        # true to add a small stylesheet for figures
```

<!-- #endregion figure -->

### 20. Maps and 3D Models
<!-- #region geo -->

The geo processor renders fenced `geojson` and `topojson` blocks as
interactive maps, and `stl` blocks as 3D models, as GitHub does. It is not
enabled by default: add `geo` to the processors you use.

```yml
jekyll-spaceship:
  processors:
    - defaults
    - geo
```

A block such as:

````text
```geojson
{
  "type": "Feature",
  "properties": { "name": "Paris" },
  "geometry": { "type": "Point", "coordinates": [2.35, 48.85] }
}
```
````

becomes a [Leaflet](https://leafletjs.com/) map with OpenStreetMap tiles,
zoomed to fit the data. Clicking a feature shows its properties.
`topojson` blocks are drawn the same way, every object of the topology
converted with [topojson-client](https://github.com/topojson/topojson-client).
ASCII `stl` blocks (from `solid` to `endsolid`) become a
[three.js](https://threejs.org/) viewer: drag to rotate, scroll to zoom.

The data is checked when the site is built and stays in the page, in a
`<script type="application/json">` inside a `div.geo-map` (with
`data-type="geojson"` or `"topojson"`) or a `div.stl-model`. A block that is
not valid JSON or ASCII STL is left as code, with a build warning. The code
block is kept in a `<noscript>`, and is shown in place of the map or model
when JavaScript is off or the libraries can't be loaded.

The libraries are loaded only on pages with such blocks, once per page:
Leaflet's stylesheet and script for maps, topojson-client for TopoJSON, and
an import map for three.js (`three` and `three/addons/`) for models. The
options and their defaults:

```yml
jekyll-spaceship:
  geo:
    leaflet:
      css: https://cdn.jsdelivr.net/npm/leaflet@1.9.4/dist/leaflet.css
      js: https://cdn.jsdelivr.net/npm/leaflet@1.9.4/dist/leaflet.js
    topojson: https://cdn.jsdelivr.net/npm/topojson-client@3.1.0/dist/topojson-client.min.js
    # base url of the three package: build/ and examples/jsm/ are under it
    three: https://cdn.jsdelivr.net/npm/three@0.188.0/
    tiles: https://tile.openstreetmap.org/{z}/{x}/{y}.png
    attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors'
    height: 400px            # height of maps and models
```

Point the URLs at your own copies to host the libraries yourself. Check
the usage policy of the tile server you use: OpenStreetMap's tiles are meant
for light use.

<!-- #endregion geo -->

### 21. Keyboard Keys
<!-- #region keys -->

The keys processor renders key combinations written as in MkDocs
([pymdownx.keys](https://facelessuser.github.io/pymdown-extensions/extensions/keys/)),
with the same markup. It is not enabled by default: add `keys` to
the processors you use.

```yml
jekyll-spaceship:
  processors:
    - defaults
    - keys
```

Write keys between `++`, separated by `+`:

```markdown
Press ++ctrl+alt+del++ to restart, or ++cmd+k++ in the editor.
Use ++ctrl+"My Key"++ or ++"Any text"++ for keys with no name.
```

```html
<span class="keys"><kbd class="key-control">Ctrl</kbd><span>+</span><kbd class="key-alt">Alt</kbd><span>+</span><kbd class="key-delete">Del</kbd></span>
```

Key names are those of pymdownx.keys, in any case: modifiers (`ctrl`,
`alt`, `shift`, `cmd`, `option`, `win`, `fn`, `meta`, `super`, also with
`left-`/`right-`), `enter`/`return`, `tab`, `esc`, `space`, `backspace`,
`del`, `ins`, arrows (`up`, `arrow-up`, ...), `home`, `end`, `page-up`,
`page-down`, `f1` to `f24`, letters, digits and punctuation names such as
`minus` or `slash`. Other names are shown as written, with a capital first
letter. Quoted text (in `"` or `'`, with `\"` for a quote) is shown as it
is. Keys are not rendered in code, nor in `C++` or `a ++ b`; write `\++`
for two plus signs that start no keys.

Pages with keys get a small stylesheet for light and dark themes that also
shows symbols next to key names, as MkDocs Material does (⌘ Cmd, ⇧ Shift,
↑ Up, Enter ⏎, ...). It comes before your own stylesheets, so your CSS
overrides it. The options and their defaults:

```yml
jekyll-spaceship:
  keys:
    css: true       # false to style the keys yourself
    class: keys     # class of the element holding the keys
    separator: '+'  # text between keys; '' for none
```

<!-- #endregion keys -->

### 22. Wiki Links
<!-- #region wiki -->

The wiki processor links pages the way Obsidian, Foam and other wiki-style
note tools do, with `[[…]]`. It is not enabled by default: add
`wiki` to the processors you use.

```yml
jekyll-spaceship:
  processors:
    - defaults
    - wiki
```

```markdown
See [[Getting Started]], the [[setup#Install|install steps]] and [[#Usage]].

![[diagram.png]] ![[diagram.png|The build pipeline]] ![[diagram.png|300]]
```

```html
<a class="wiki-link" href="/getting-started.html">Getting Started</a>
<a class="wiki-link" href="/docs/setup.html#install">install steps</a>
<img src="/assets/diagram.png" alt="diagram">
```

- `[[Name]]` links the page, post or collection document (with output) whose
  title or file name (with or without its extension) is `Name`, ignoring case
  and treating `-`, `_` and spaces alike. A title wins over a file name, and
  `docs/guide/index.md` is also named `guide`. `[[path/to/page]]` matches the
  end of a path, and static files are linked by name too (`[[manual.pdf]]`).
- `[[Name|label]]` sets the link text. In a table cell, write `[[Name\|label]]`
  or `[[Name|label]]`: both stay in one cell.
- `[[Name#Heading]]` links a heading of the page, and `[[#Heading]]` one of the
  same page, with the id your Markdown converter gives that heading.
- `![[image.png]]` embeds an image of the site; after the `|` comes its alt
  text or a size (`300` or `300x200`). `![[Page]]` links the page (pages are
  not embedded).
- Links use the site's `baseurl`, as `relative_url` does.
- A name that matches several pages links the first one, pages before static
  files, by path, and logs a warning. A link with no target is shown as
  `<span class="wiki-link-missing">label</span>` and logs a warning naming the
  page.
- Links are not made in code (so `[[ -f file ]]` in a shell example stays as
  written), in HTML attributes or comments; write `\[[` for brackets that start
  no link.

Links are resolved before Kramdown reads the page, so a `|` never splits a
table and the links are part of `page.content` (in feeds and excerpts too).
With the build cache, pages with wiki links are processed again whenever the
site's pages, titles or URLs change. Only Markdown pages are handled. The
options and their defaults:

```yml
jekyll-spaceship:
  wiki:
    class: wiki-link                  # class of the links
    missing_class: wiki-link-missing  # class of links with no target
    warn: true                        # false to log no warnings
```

<!-- #endregion wiki -->

### 23. Pagination
<!-- #region paginate -->

The paginate processor splits a list of posts (or of any collection's items)
across numbered pages. Add `paginate:` to the front matter of any page,
Markdown or HTML, in any folder. It is enabled by default but does nothing
until your site has pagination config. Unlike the other processors it makes
pages: they are added before other plugins run, so sitemap, feed and SEO
plugins see them.

Sites using [jekyll-paginate](https://github.com/jekyll/jekyll-paginate) or
[jekyll-paginate-v2](https://github.com/sverrirs/jekyll-paginate-v2) can
switch by removing the gem: their config keeps working (see
[Migrating](#migrating-from-jekyll-paginate-or-jekyll-paginate-v2)).

#### Quick start

```yml
---
title: Blog
paginate: posts
---
```

```liquid
{% for post in paginator.items %}
  <h2><a href="{{ post.url | relative_url }}">{{ post.title }}</a></h2>
{% endfor %}

{% pagination %}
```

That's all: the posts, newest first, 10 per page. Page 1 is the page itself
(`/blog/`); later pages are nested under it (`/blog/page/2/`), and
`{% pagination %}` renders the page navigation.

#### Config

`paginate:` is a collection name, or a map of options:

```yml
paginate:
  collections: [posts, notes]    # collection names
  per_page: [5, 10]              # 5 on page 1, then 10 per page
  where: { category: news }      # which items (see below)
  sort: [-pinned, -date]         # their order (see below)
  permalink: page/:num           # later pages
  title: ":title - page :num"    # titles of later pages
  description: ":description (page :num of :max)"   # descriptions of later pages
```

| Option | Default | Meaning |
|:--- |:--- |:--- |
| `collections` | `posts` | Collection(s) to list: a name, a list, or `a, b`. `paginate: notes` is short for `collections: notes`. |
| `per_page` | `10` | Items per page, or a list of sizes: `[5, 10]` puts 5 items on page 1 and 10 on each later page (the last size repeats). Counts and links take it into account. |
| `where` | | Only the items matching these conditions ([`where`](#where)). |
| `sort` | `-date` | The order of the items ([`sort`](#sort)). |
| `permalink` | `page/:num` | URL of later pages, relative to the page, or absolute when it starts with `/`. `:num` is the page number, `:max` the number of pages. |
| `title` | `:title - page :num` | Title of later pages (`:title`, `:num`, `:max`). Page 1 keeps its title. |
| `description` | `:description (page :num of :max)` | Description of later pages, or `false` to keep page 1's ([page metadata](#search-friendly-page-metadata)). |
| `group_description` | `:name - :description` | Description of the first page of each group, with the placeholders of group titles, or `false` to keep the page's. The group's later pages build on it ([page metadata](#search-friendly-page-metadata)). |
| `offset` | `0` | Items to skip at the start of the list. |
| `limit` | `0` | Most pages to make (0: all). |
| `group` | | Split the list into groups, each with its own pages ([grouping](#grouping-and-archives)). |
| `overview` | `false` | With `group`, the page lists its groups instead of its items ([overview pages](#overview-pages)). |
| `index` | `true` | `false`: with `group`, only the group pages are written, not the page itself ([overview pages](#overview-pages)). |
| `lists` | `false` | `true` or a list name: each item gets its place in the list and its groups' lists ([lists](#lists-and-series-navigation)). |
| `stable` | `false` | Numbered pages keep their items as new ones arrive ([stable page numbers](#stable-page-numbers)). |

Placeholders are filled in once, all of them: `p/:num/:num` gives `p/2/2`,
and a page titled `Season :num` keeps `:num` in its title.

**Site defaults** go in the processor config, next to its `navigation:` and
`css:` options; a page's own options override them:

```yml
# _config.yml
jekyll-spaceship:
  paginate:
    defaults:          # defaults of every page's `paginate:`
      per_page: 5
      sort: -date
```

Problems in the defaults are named once per build, as `_config.yml`'s.
`paginate:` in `_config.yml` stays jekyll-paginate's config, a number (posts
per page of `index.html`); a map there is ignored, with a warning saying
where defaults go.

**URLs:** page 1 is the page's own URL. Later pages are nested under it and
end in the site's `permalink` style: `/blog/page/2/` with `pretty` (or any
permalink ending with `/`), `/blog/page/2.html` with the default `date`
style, and `/blog/page/2` for extensionless permalinks. A `permalink` ending
with `/` or an extension keeps its own ending. The `baseurl` is added by
`relative_url` and by `{% pagination %}`.

**Items** are those Jekyll publishes (drafts, `published: false` and future
items follow your `future`, `unpublished` and `--drafts` settings), without
those with `hidden: true` and pagination templates (items with `paginate:`
or `pagination: { enabled: true }` front matter). An item with any other
`pagination:` front matter is listed; jekyll-paginate-v2's config leaves out
every item with `pagination:`, as that plugin does. Filters and `offset`
apply before counting, so totals are right.

**Generated pages** are copies of the page (front matter, defaults, layout
and content). `page.paginated` holds `source` (the URL of page 1), `page`,
`total_pages` and `mode` (`paginate`); `page.pagination` is left to
jekyll-paginate-v2's config. Each later page has a file name
that says where it comes from, e.g. `blog/index-page-2.md`. Two pages written
to the same file stop the build with an error.

**Problems are warnings:** an unknown option is named in one warning per page,
a bad value is named with the page's path and its default is used, and an
empty list makes one empty page. A page is checked for its own options only;
the site defaults are checked once.

A page with `paginate:` front matter is paginated by it only: its
`pagination:` front matter (jekyll-paginate-v2) or `paginate:` in
`_config.yml` (jekyll-paginate, if it is that plugin's `index.html`) doesn't
apply to it, and the build warns once, naming the page. A page's
`jekyll-spaceship` front matter can turn pagination off for it, as for any
processor.

#### `where`

Every condition must hold. Field names match in any case, and nested fields
are written with dots (`author.name`) or as nested maps. `category` is
`categories` and `tag` is `tags`: Jekyll collects a post's `category`,
`categories` and folders (`news/_posts/`) into `categories`, and `tag` and
`tags` into `tags`, so `category: news` finds every post in `news`, however
it got there.

```yml
where:
  category: news                 # exact value (any case), or an item of a list field
  tag: [ruby, go]                # any of these
  series: { all: [a, b] }        # all of these; also { any: [...] } and { none: [...] }
  title: /^Release \d/i          # a regular expression; also { regex: "^Release" }
  image: { exists: true }        # set and not empty; also { missing: true }
  weight: { min: 1, max: 5 }     # numbers, inclusive
  date: { min: 2024-01-01 }      # dates, inclusive
  author.name: Ann               # a nested field, as author: { name: Ann }
  or:                            # any of these groups; also and:
    - { featured: true }
    - { tag: { any: [news] } }
```

| Condition | Matches |
|:--- |:--- |
| `category: ...`, `tag: ...` | The same as `categories: ...`, `tags: ...`. |
| `field: value` | The value, or a list field containing it. Strings compare in any case; numbers, `true` and `false` only match the same type (`3` doesn't match `"3"`). `field: ~` matches a missing field. |
| `field: [a, b]`, `{ any: [...] }` | Any of the values. |
| `{ all: [...] }`, `{ none: [...] }` | All of them, or none of them. |
| `field: /regex/flags`, `{ regex: ... }` | A regular expression (`i`, `m`, `x` flags). List values can be regular expressions too. `{ is: "/text/" }` matches a value literally. |
| `{ exists: true }`, `{ missing: true }` | A field that is set, or missing; empty values (`""`, `[]`) count as missing. |
| `{ min: ..., max: ... }` | Numbers, or dates, inclusive. |
| `and: [...]`, `or: [...]` | All, or any, of the groups (each a map of conditions). |

To add items whatever the other conditions say, put them in an `or:`
(`or: [{ category: news }, { pinned: true }]`); to leave items out whatever
they say, add a `none:` condition (`tag: { none: [draft-notes] }`).

`and` and `or` are the only reserved words. Field names match in any case,
so a field named `and` or `or` is written in another case: `Or: x` filters
the field `or`.

**Dates:** a string is read as a date only in a date operation (`min`, `max`,
or compared with a date such as `date: 2024-05-01`) and only in ISO 8601
form (`2024-05-01`, `2024-05-01T10:00:00+02:00`); other strings are never
read as dates. A date without a time compares by day.

#### `sort`

```yml
sort: title                      # one field, ascending
sort: -date                      # a leading - for descending
sort: [-pinned, -date, title]    # by pinned, then date, then title
sort: { by: [series, title], empty: first, reverse: true }
sort: none                       # the collection's own order, e.g. its manual `order:` (Jekyll 4)
```

Sorting is stable: items equal on every field keep Jekyll's order. Strings
sort in natural order (`Post 9` before `Post 10`), ignoring case and
accents. Empty values go last whatever the direction; `empty: first` puts
them first. `reverse: true` turns every field around.

#### The `paginator` object

| Field | Value |
|:--- |:--- |
| `items` | The items of this page. |
| `page` | This page's number. |
| `per_page` | The size of this page (with `per_page: [5, 10]`, 5 on page 1 and 10 later; on [stable](#stable-page-numbers) pages, the items page 1 holds). |
| `total_items`, `total_pages` | Items and pages in all. |
| `url` | This page's URL. |
| `first`, `previous`, `next`, `last` | `{ num, url }` of that page, or `nil` (no previous page on page 1, no next on the last). |
| `pages` | Every page: `{ num, url, current }`, made as it is read: a `for` loop with `offset` and `limit` costs only the pages shown. |
| `group` | On a group page, its group: `{ name, slug, url, count, level, previous, next, first, last }` ([group navigation](#group-navigation)); else `nil`. |
| `groups` | On a group page, its group and those above it, one per level, from the first; else `[]`. |

**Every URL leaves out the `baseurl`**, as `page.url` and `post.url` do: pipe
it through `relative_url` (or `absolute_url`).

```liquid
{% if paginator.previous %}
  <a href="{{ paginator.previous.url | relative_url }}" rel="prev">Newer</a>
{% endif %}
{% for p in paginator.pages %}
  <a href="{{ p.url | relative_url }}" {% if p.current %}aria-current="page"{% endif %}>{{ p.num }}</a>
{% endfor %}
```

The names of jekyll-paginate and jekyll-paginate-v2 are there too, so theme
templates written for those plugins work unchanged:

| Plugin name | Value |
|:--- |:--- |
| `posts`, `total_posts` | `items`, `total_items` |
| `page_path` | `url` |
| `previous_page`, `previous_page_path` | `previous.num`, `previous.url` |
| `next_page`, `next_page_path` | `next.num`, `next.url` |
| `first_page`, `first_page_path` | `first.num`, `first.url` |
| `last_page`, `last_page_path` | `last.num`, `last.url` |
| `page_trail` | `nil`, as jekyll-paginate-v2 gives without `trail:`; use `pages` |

While such a page renders, `site.paginate` (the page size, unless
`_config.yml` sets `paginate:` to a number) and `site.paginate_path` (the
pattern of its later pages) are set as jekyll-paginate would set them, for
themes that read them (Minimal Mistakes, Chirpy, minima). Other pages never
see them.

#### The `{% pagination %}` tag

```liquid
{% pagination %}
{% pagination window: 1, ends: false, previous: "Newer", next: "Older" %}
```

It renders the navigation of the page's `paginator`, with either config, and
nothing on pages that aren't paginated or have one page. On page 2 of 9, with
`window: 1`:

```html
<nav class="pagination" aria-label="Pagination" data-paginate-nav>
  <ul class="pagination-list">
    <li class="pagination-item pagination-previous"><a class="pagination-link" href="/blog/" rel="prev">Previous</a></li>
    <li class="pagination-item"><a class="pagination-link" href="/blog/">1</a></li>
    <li class="pagination-item"><a class="pagination-link pagination-current" href="/blog/page/2/" aria-current="page">2</a></li>
    <li class="pagination-item"><a class="pagination-link" href="/blog/page/3/">3</a></li>
    <li class="pagination-item pagination-gap"><span aria-hidden="true">…</span></li>
    <li class="pagination-item"><a class="pagination-link" href="/blog/page/9/">9</a></li>
    <li class="pagination-item pagination-next"><a class="pagination-link" href="/blog/page/3/" rel="next">Next</a></li>
  </ul>
</nav>
```

On the first page, Previous is
`<li class="pagination-item pagination-previous"><span class="pagination-link pagination-disabled">Previous</span></li>`
(or left out with `disabled: hide`), and Next likewise on the last.

| Option | Default | Meaning |
|:--- |:--- |:--- |
| `window` | `2` | Pages shown on each side of the current one. A gap of one page shows that page. |
| `ends` | `true` | Always show the first and last page. |
| `disabled` | `span` | Previous / Next that lead nowhere: a disabled `<span>`, or `hide`. |
| `class` | `pagination` | Class of the `nav`, and prefix of its parts' classes. |
| `previous`, `next`, `label`, `gap` | `Previous`, `Next`, `Pagination`, `…` | Labels; `label` is the `aria-label`. |
| `style`, `loads`, `button`, `loading`, `loaded` | `pages`, ... | A [Load more](#load-more-and-infinite-scroll) button or infinite scroll. |

Options are taken from the tag's arguments (Liquid values such as
`page.older` work), then labels in `_data/pagination.yml`, then site
defaults in the processor config:

```yml
# _data/pagination.yml: for every language, or per `lang` of the page or site
previous: Previous
fr:
  previous: Précédent
  next: Suivant
```

```yml
# _config.yml
jekyll-spaceship:
  paginate:
    css: true          # the default styles; false for none, { dark: true } or { dark: auto }
    navigation:
      window: 1
      label: Pages
```

Pages using the tag get small default styles, once per page and before your
own stylesheets so they can override them. They are light, on the page's own
background, with text contrast of at least 4.5:1 on white (links 5.2:1). The
current page is also bold, and outlined in forced-colors (high contrast)
mode; every link is at least 2.75em (44px at 16px) tall and wide.

| `css:` | Styles |
|:--- |:--- |
| `true` (default) | Light. |
| `{ dark: true }` | Dark, on its own dark background (text contrast 5.6:1 and more). |
| `{ dark: auto }` | Light or dark, as the reader's system prefers (`prefers-color-scheme`). |
| `false` | None. |

#### Grouping and archives

`group:` splits a paginated list by a front matter field. Every group gets
its own pages, paginated like the list (same `per_page`, `sort` and later
page URLs), and the page itself still lists every item. One concept covers
tag, category, date, A–Z and author archives:

```yml
paginate:
  group: tags                              # /tags/ruby/, /tags/go/, ...
```

```yml
paginate:
  group: [category, subcategory]           # /category/books/, /category/books/fiction/
```

```yml
paginate:
  group: [{ on: date, by: year }, { on: date, by: month }]   # /2024/, /2024/05/
```

```yml
paginate:
  group: { on: title, by: letter, other: "0-9" }             # /a/, /b/, ..., /0-9/
  sort: title
```

```yml
paginate:
  group: { on: author.name, permalink: "/authors/:group/", title: "Posts by :name" }
```

`group:` is a field name, a map, or a list of them for nested levels. The
map's options:

| Option | Default | Meaning |
|:--- |:--- |:--- |
| `on` | | The field, any case; nested fields with dots (`author.name`). `category` reads `categories` and `tag` reads `tags`, as in [`where`](#where) (the URL folder keeps the name you wrote). |
| `by` | | `year`, `month` or `day` to group dates, `letter` to group by first letter. |
| `other` | `0-9` | With `by: letter`, the group of values that don't start with a letter. |
| `where` | | Only groups whose value matches: a value, a list, `/regex/` or a map of operators, as in [`where`](#where) (`where: { none: [draft] }`). |
| `sort` | `name` (dates: `-name`) | Group order: `name`, `-name`, `count`, `-count`, or `none` (first seen). Names sort in natural, accent-aware order; dates newest first. |
| `permalink` | see below | URL of the group's first page. |
| `title` | `:name - :title` | Title of the group's first page. |
| `layout` | the page's | Layout of the group's pages. |
| `slugify` | `default` | Jekyll's slugify mode for the group's slug (`raw`, `default`, `pretty`, `ascii`, `latin`, `none`), or `{ mode: ascii, cased: true }`. |
| `stable` | the page's | [Stable page numbers](#stable-page-numbers) for the group's pages: `true` or `false`. |

**Values:** a list field puts the item in a group per value. Values are
trimmed and compared ignoring case (and Unicode forms), and the group is
named as the value was first written, in the collection's order (oldest
first), so new posts don't rename groups. Items without the field, and
groups whose items are all hidden (`hidden: true`, unpublished, future),
get no page.

**Placeholders** in `permalink` and `title`: `:group` is the group's slug,
`:name` its name as written, `:group1`, `:name1`, `:group2`, ... those of
the group at that level (for nested groups), and in `title` only, `:title`
is the title of the page above (the paginated page's, or the parent
group's). Each placeholder is replaced wherever it appears.

**URLs:** a relative `permalink` is relative to the page above (the
paginated page for the first level, the parent group for the next), an
absolute one starts with `/`. By default the first level is in a folder
named after the field, under the page (`/blog/tags/ruby/`), unless the
page's URL already ends with it (a `/tags/` page gives `/tags/ruby/`).
Deeper levels nest in their parent (`/category/books/fiction/`), date groups
go under the page by date (`/2024/`, `/2024/05/`, `/2024/05/03/`) and letter
groups under the page (`/a/`). URLs end in the site's `permalink` style, and
later pages nest under each group's first page (`/tags/ruby/page/2/`).

**Slugs** are readable: Jekyll's `default` slugify mode keeps Unicode
letters and lower-cases the rest (`machine learning`: `machine-learning`,
`Paixão`: `paixão`, `中文`: `中文`). URLs are escaped as Jekyll escapes them
(`/tags/%E4%B8%AD%E6%96%87/`) and the files are written where they say
(`tags/中文/index.html`). Values that give the same slug, such as `C++` and
`C#`, are never merged and never overwrite each other: in first-seen order,
the first gets the slug (`c`) and the next ones `c-2`, `c-3`, and the build
logs one warning naming them. A value with nothing left to slug keeps its
characters (`+++`).

A group page is a copy of the paginated page at the group's URL, with the
group's title, layout and items. Two pages written to the same file stop
the build with an error, as for any paginated page.

#### Group navigation

On a group page, `paginator.group` is the current group:

| Field | Value |
|:--- |:--- |
| `name`, `slug` | Its name as written, and its slug. |
| `url` | Its first page (without the `baseurl`). |
| `count` | Its items. |
| `level` | Its level, from 1. |
| `previous`, `next`, `first`, `last` | The group before and after it (or `nil`), and the first and last, among the groups of its parent: `{ name, slug, url, count, level }`. |

`paginator.groups` has one such entry per level, from the first to the
current one, for breadcrumbs. Both are `nil` and `[]` elsewhere.

```liquid
{% assign g = paginator.group %}
<nav>
  {% if g.previous %}<a href="{{ g.previous.url | relative_url }}">← {{ g.previous.name }}</a>{% endif %}
  <strong>{{ g.name }} ({{ g.count }})</strong>
  {% if g.next %}<a href="{{ g.next.url | relative_url }}">{{ g.next.name }} →</a>{% endif %}
</nav>
```

#### Lists and series navigation

Jekyll's `page.previous` and `page.next` step through every post by date.
For "next in this series", "next in Ruby" or "Part 2 of 5", give a paginated
page `lists: true`: each of its items then knows its place in the list,
and in the list of each of its groups.

```yml
---
title: Rails Guide
paginate:
  where: { series: rails-guide }
  sort: date                     # part 1 first
  lists: true                    # or a name: lists: rails
---
```

Each item gets `page.lists`, a map of its lists by name:

| Field | Value |
|:--- |:--- |
| `name` | The list's name. |
| `title` | The page's title, or the group's name. |
| `url` | The list's first page (without the `baseurl`). |
| `index`, `total` | The item's place, from 1, and the list's size. |
| `previous`, `next` | The items before and after it in the list's order, as on its pages: `{ title, url }`, or `nil` at the ends. |
| `first`, `last` | The first and last items: `{ title, url }`. |

A list is named after the page's last URL part (`rails-guide` for
`/rails-guide/` or `/rails-guide.html`, `index` for the site's root), or
`lists: <name>`. A group's list is named after its slug, with the slugs
of the levels above for nested groups (`ruby`, `books/fiction`, `2024/05`),
after the name given (`lists: tag` gives `tag/ruby`). The page's own
list is there too, unless it is an overview. Two lists with the same name
are a warning: the first keeps it. An item whose front matter has `lists:`
keeps it, with a warning.

An item can be in several lists, so pick the one to show by name:

```liquid
{% assign part = page.lists.rails-guide %}
{% if part %}
  <p>Part {{ part.index }} of {{ part.total }} in <a href="{{ part.url | relative_url }}">{{ part.title }}</a></p>
  {% if part.next %}<a href="{{ part.next.url | relative_url }}">Next: {{ part.next.title }}</a>{% endif %}
{% endif %}
```

Or let `{% list_nav %}` render it: `{% list_nav rails-guide %}` (a list
name, quoted or not, or a Liquid value such as `page.series`), or
`{% list_nav %}` for an item in one list only. It renders nothing for an item
outside the list.

```html
<nav class="list-nav" aria-label="Rails Guide" data-paginate-list-nav>
  <p class="list-nav-position">Part 2 of 3 in <a href="/rails-guide/">Rails Guide</a></p>
  <ul class="list-nav-list">
    <li class="list-nav-item list-nav-previous"><a class="list-nav-link" href="/2024/01/01/setup/" rel="prev"><span class="list-nav-label">Previous</span> <span class="list-nav-title">Setup</span></a></li>
    <li class="list-nav-item list-nav-next"><a class="list-nav-link" href="/2024/01/03/views/" rel="next"><span class="list-nav-label">Next</span> <span class="list-nav-title">Views</span></a></li>
  </ul>
</nav>
```

| Option | Default | Meaning |
|:--- |:--- |:--- |
| `class` | `list-nav` | Class of the `nav`, and prefix of its parts' classes. |
| `label` | `:title` | The `aria-label` (`:title`: the list's title). |
| `position` | `Part :index of :total in :title` | The position text; `:title` links to the list. |
| `previous`, `next` | `Previous`, `Next` | Labels of the links. |

Options are taken from the tag's arguments
(`{% list_nav rails-guide, previous: "Back" %}`), then from `list_nav:` in
`_data/pagination.yml`, for every language or per `lang`:

```yml
# _data/pagination.yml
fr:
  list_nav:
    position: "Partie :index sur :total de :title"
    previous: Précédent
    next: Suivant
```

Its default styles follow the navigation's [`css` setting](#the--pagination--tag):
light by default, dark with `css: { dark: true }` or `{ dark: auto }`, none
with `css: false`, with the same colours (text contrast of at least 4.5:1)
and links at least 44px tall.

The places are given before any page renders, so list pages can read
`item.lists` too, and they are worked out again on every build (and on every
`jekyll serve` rebuild): adding a post to a series updates the items around
it, and the build cache renders them again.

#### Stable page numbers

In a newest-first list, every new post moves every item one place, so
`/blog/page/5/` shows other posts after each post: bookmarks, caches and
search results point at pages that changed. With `stable: true`, numbered
pages are filled from the oldest item and numbered from it, so a numbered
page keeps its items for good:

```yml
paginate:
  per_page: 3
  stable: true
```

With 7 posts, P1 the oldest:

| URL | Page | Items |
|:--- |:--- |:--- |
| `/blog/` | 1 | P7 |
| `/blog/page/2/` | 2 | P6, P5, P4 |
| `/blog/page/1/` | 3 | P3, P2, P1 |

After P8, P9 and P10:

| URL | Page | Items |
|:--- |:--- |:--- |
| `/blog/` | 1 | P10 |
| `/blog/page/3/` | 2 | P9, P8, P7 |
| `/blog/page/2/` | 3 | P6, P5, P4 |
| `/blog/page/1/` | 4 | P3, P2, P1 |

- **The page itself** (`/blog/`) is page 1 and holds the newest items that
  don't fill a page: 1 to `per_page` of them. It is the only page whose
  items change as posts are added.
- **A numbered page** holds `per_page` items, always. The number in its URL
  counts from the oldest page, and it gets that URL once it is full and a
  newer item has arrived, so a numbered URL never shows other items when
  newer ones are added, however many at a time.
- **Page numbers** in `paginator` and `{% pagination %}` still count from
  the newest page: page 1 is the page itself, Next leads to older items, and
  themes keep working. So the second page has the highest number in its
  URL (`/blog/page/3/` above), and a page's place (`paginator.page`,
  `total_pages`, its Previous and Next) changes as pages are added; its items
  and URL don't. `:num` in `title` is the number in the URL, so titles stay
  too.

What it can't keep: an item added between older ones (a post dated in the
past), removed or re-sorted changes the numbered pages from its place up to
the newest ones; older pages keep their items. It counts on new items coming
first in the list, as with the default `sort: -date`.

Why not number pages from the newest, as without `stable`, and only fill
them from the oldest? Then adding posts fills page 1, and once it is full a
new page 2 appears and every older page is renumbered: `/blog/page/5/` would
again show other posts, every `per_page` posts instead of every post.
Counting the URL numbers from the oldest page is the only way to keep a URL's
items fixed while page 1 stays the newest page.

With the other options:

- `per_page: [5, 10]`: numbered pages hold 10 (the last size) and the page
  itself at least 5 (the first size). When fewer than 5 are left over, the
  newest full page is shown on the page itself too, until it gets its URL:
  page 1 holds 5 to 14 items. Sizes in between are not used.
- `offset` skips the newest items, as before. `limit` keeps the newest pages:
  older pages are left out, so their URLs disappear instead of changing.
- With `group`, every group's pages are stable too; `stable:` on a group
  level overrides the page's. Overview pages, which list groups, are not
  made stable: new groups come in name order.
- [Lists](#lists-and-series-navigation) follow the same pages and order.
- `:max` in `permalink` (the highest number) moves numbered pages as pages
  are added, and is named in a warning. Themes that build page links from
  `site.paginate_path` and a page number get the wrong URLs: use
  `paginator`'s links or `{% pagination %}`.

#### Overview pages

With `overview: true`, the paginated page lists its groups instead of its
items, paginated the same way. Each of `paginator.items` is
`{ name, slug, url, count }`; with nested groups, every group above the last
level lists its child groups too (`/category/books/` lists its
subcategories). It is opt-in per page; without it, the page lists every
item and the group pages are made alongside it.

With `index: false`, the page itself is not written, only its group pages:
`/tags/ruby/` and `/tags/go/`, but no `/tags/`. Use it when another page
(your own `tags.md`, say) is at that URL, or when there should be none:

```yml
jekyll-spaceship:
  paginate:
    pages:
      - permalink: /tag/
        paginate: { group: { on: tags, layout: tag }, index: false }
```

```yml
---
title: Tags
paginate: { group: tags, overview: true, per_page: 50 }
---
```

```liquid
<ul>
{% for tag in paginator.items %}
  <li><a href="{{ tag.url | relative_url }}">{{ tag.name }}</a> ({{ tag.count }})</li>
{% endfor %}
</ul>
```

#### Pages defined in config

A paginated page can be declared in `_config.yml`, without a source file:

```yml
jekyll-spaceship:
  paginate:
    pages:
      - permalink: /tags/
        title: Tags
        content: "<p>Every tag on this site.</p>"   # optional, Liquid and HTML
        paginate: { group: tags, overview: true }
      - permalink: /archive/
        title: Archive
        layout: archive
        paginate: { group: [{ on: date, by: year }], per_page: 20 }
```

Every key but `content` is the page's front matter (`paginate:` is `true`
when not given), and the site's front matter defaults apply to it by its
path (`tags/index.html`). Such pages are paginated exactly like pages with
`paginate:` front matter, and the build stops with an error if one would
overwrite another file.

#### Pages without layout files

Pages defined in config, and group pages, show their items with a built-in
list when there is no layout to do it:

- a layout that exists, the site's or the theme's, is always used;
- when no layout is given, the site's `default` layout shows the page's
  content followed by the built-in list;
- when the layout asked for doesn't exist, or none is given and there is no
  `default` layout, a built-in page shows them.

The list is accessible markup: a `<section>` with the page title as its
heading, an `<ol>` of the items (linked title, `<time datetime>`, excerpt),
or of the groups with their counts on overview pages, then
`{% pagination %}`. Its small default styles follow the navigation's
[`css` setting](#the--pagination--tag): light by default (text contrast
4.5:1 and more, links at least 44px tall), dark on its own background with
`css: { dark: true }`, as the reader's system prefers with
`css: { dark: auto }`, and none with `css: false`.

#### Load more and infinite scroll

```liquid
{% pagination style: more %}
{% pagination style: infinite, loads: 3 %}
```

```yml
# _config.yml: the default for every {% pagination %}
jekyll-spaceship:
  paginate:
    navigation:
      style: more          # pages (default), more or infinite
```

The tag still renders the page links, so everything works without
JavaScript. A small script, added once to pages that use these styles,
turns them into a **Load more** button that appends the next page's items
in place:

- it fetches the next page's **HTML** (same origin only), takes the children
  of its `data-paginate-items` element and appends copies of them to this
  page's, so your theme keeps its own item markup;
- it's a real `<button>`; the list is `aria-busy` while it loads, and a
  polite live region then says "Loaded 2 more, 4 of 5";
- focus moves to the first new item (given `tabindex="-1"`);
- the address becomes the loaded page's (`history.replaceState`), so reload
  and bookmarks land on a real page, and Back leaves the list as after any
  change made in place;
- if the page fails to load, the link is followed instead;
- there is no animation.

With `style: infinite` the next page also loads as the button scrolls into
view, at most `loads` times (default `3`), so the footer stays reachable;
the button stays for the rest. Focus doesn't move on these loads. Browsers
without `IntersectionObserver` get the button.

Mark the list in your layout with `data-paginate-items`; each of its element
children is an item. The built-in list has it already:

```liquid
<ol class="posts" data-paginate-items>
  {% for post in paginator.items %}
    <li><a href="{{ post.url | relative_url }}">{{ post.title | escape }}</a></li>
  {% endfor %}
</ol>
{% pagination style: more %}
```

<!-- #region csp-pagination -->

One list per page: the script uses the first `data-paginate-items` element
and the last navigation with a `more` style. Scripts inside new items are
left out. The script is inline and the same on every page, so a
`Content-Security-Policy` can allow it by its hash.

The processor also adds an inline `<style data-spaceship="pagination">`
(with `css:` on, the default) whose text depends on what the page uses
(the navigation's class, the built-in list, list navigation, dark mode),
so no single hash covers it. On sites with a strict CSP (no
`'unsafe-inline'` styles), set `css: false` and put the styles in the
site's stylesheet: build once with `css:` on, then copy the text of the
`<style data-spaceship="pagination">` element from a page that uses each
part you need (or from all of them), into your CSS:

```yml
# _config.yml
jekyll-spaceship:
  paginate:
    css: false          # no inline <style>; the "Load more" script stays
```

<!-- #endregion csp-pagination -->

| Option | Default | Meaning |
|:--- |:--- |:--- |
| `style` | `pages` | `pages`, `more` or `infinite`; a style's name needs no quotes. |
| `loads` | `3` | With `infinite`, how many pages load by themselves. |
| `button`, `loading` | `Load more`, `Loading…` | The button's text, and while it loads. |
| `loaded` | `Loaded :count more, :shown of :total` | What the live region says. |

Like the other labels, `button`, `loading` and `loaded` can be translated in
`_data/pagination.yml`. The button and its status take the navigation's
`css` styles: at least 44px tall, text contrast 5.2:1 (light) and 6.5:1
(dark).

#### Data attributes

Pagination's HTML is marked with data attributes, one scheme for all of it.
Markup that themes may select, style or script has `data-paginate-*`:

| Attribute | On |
|:--- |:--- |
| `data-paginate-items` | The element whose children are the items; mark your own list with it for [Load more](#load-more-and-infinite-scroll). The built-in list has it. |
| `data-paginate-nav` | The `nav` of `{% pagination %}`. |
| `data-paginate-style`, `-loads`, `-button`, `-loading`, `-loaded`, `-shown`, `-total` | That `nav`, with a `more` or `infinite` style: what the script reads. |
| `data-paginate-list` | The `section` of the [built-in list](#pages-without-layout-files). |
| `data-paginate-list-nav` | The `nav` of [`{% list_nav %}`](#lists-and-series-navigation). |

The `<style>` and `<script>` the processor adds have
`data-spaceship="pagination"`, as other processors mark theirs
(`data-spaceship="alert"`, ...).

#### Search-friendly page metadata

Later pages and group pages that repeat the page's title and description
are flagged by search engines as duplicates, and a canonical URL pointing
every page at the page hides their items. So every page made for a
`paginate:` page (later pages, and the pages of its groups) gets its own:

- **title**, from `title:` (`Blog - page 2`), and from the group's `title:`
  on group pages (`ruby - Tags`);
- **description**, when the page has one; a page without a description
  never gets one invented. The first page of a group takes
  `group_description:`, with the placeholders of group titles (`:name`,
  `:group`, `:name1`, ...) and `:description` and `:title` (the group
  page's title); later pages take `description:`. On the later pages of a
  group, `:description` is the group's first page's, so each group's
  pages differ from another's (`/tags/ruby/page/2/`: "ruby - Notes on
  Ruby (page 2 of 3)"). With `group_description: false`, every group
  keeps the page's description, so later pages of different groups share
  theirs (`Notes on Ruby (page 2 of 3)` on `/tags/ruby/page/2/` and
  `/tags/go/page/2/`):

  ```yml
  # front matter
  description: Notes on Ruby       # page 2: "Notes on Ruby (page 2 of 5)"
  paginate:
    description: ":description, page :num"   # or false: the page's on every page
    group: tags
    group_description: ":name - :description" # /tags/ruby/: "ruby - Notes on Ruby"
  ```

  On [stable](#stable-page-numbers) pages, `:num` and `:max` are the
  numbers in the URLs, as in titles.

- **canonical URL**: each page is its own canonical. A `canonical_url` in
  the page's front matter stays on that page only.

The [SEO processor](#26-seo) and
[jekyll-seo-tag](https://github.com/jekyll/jekyll-seo-tag) read these
(`page.title`, `page.description`, `page.url`) and also write
`<link rel="prev">` and `<link rel="next">` from `paginator`, so
`{% seo %}` needs nothing more. The SEO processor numbers these titles
once; jekyll-seo-tag puts its own "Page 2 of 5 for " in front of the title,
so set `seo_paginator_message: ""` in `_config.yml` to number them once.

Without an SEO plugin, the processor can add the tags to the `<head>` of
paginated pages. Each is added only when the page doesn't have it already,
so nothing is written twice, with or without `{% seo %}`:

```yml
# _config.yml
jekyll-spaceship:
  paginate:
    seo:
      head: true        # <link rel="canonical"> and <meta name="description">
      rel_links: true   # <link rel="prev"> and <link rel="next">
```

Both are off by default. URLs are absolute when the site has a `url`
(`https://example.com/blog/page/2/`), else they start with the `baseurl`;
they follow the canonical URL rule of the [SEO processor](#seo-options)
(escaped as Jekyll escapes URLs, no double slash, and no `.html` with
`canonical: { drop_html: true }`), as the sitemap's do.
Pages of jekyll-paginate's and jekyll-paginate-v2's config keep the titles
and descriptions those plugins give them, and get the tags too.

#### Migrating from jekyll-paginate or jekyll-paginate-v2

**Their config still works.** Remove the gem from your `Gemfile` and from
`plugins:` in `_config.yml`; nothing else changes. The same files, page URLs,
`paginator` values and theme navigation (Minimal Mistakes, Chirpy, Beautiful
Jekyll, minima) are checked against what both plugins produce. While either
plugin is still loaded, jekyll-spaceship leaves that config to it and logs a
warning. `{% pagination %}` works with that config too.

To move to the new config, replace the old options with their equivalents:

| jekyll-paginate / jekyll-paginate-v2 | `paginate:` |
|:--- |:--- |
| `paginate: 5` (`_config.yml`) | `paginate: { per_page: 5 }` in the front matter of the page to paginate, or `per_page: 5` in the [site defaults](#config) |
| `paginate_path: /page:num/` | `permalink: page/:num` (relative to the page) or `/page/:num/` |
| `pagination: { enabled: true }` | `paginate: posts` |
| `collection: docs, notes` | `collections: [docs, notes]` |
| `category: news` | `where: { category: news }` |
| `category: news, tech` / `tag: [a, b]` | `where: { category: { all: [news, tech] } }` / `where: { tag: { all: [a, b] } }` |
| `locale: fr` | `where: { locale: fr }` |
| `sort_field: title`, `sort_reverse: true` | `sort: -title` |
| `offset`, `limit`, `title` | the same |
| `trail: { before: 2, after: 2 }` | `{% pagination window: 2 %}`, or `paginator.pages` |
| `indexpage`, `extension` | the page's own URL and the site's permalink style |
| `paginator.previous_page_path` | `paginator.previous.url` (the old name still works) |
| `paginator.posts`, `total_posts` | `paginator.items`, `total_items` (the old names still work) |

**jekyll-paginate-v2's `autopages:`** are translated to
[grouping](#grouping-and-archives) too, so they need no change (see
[below](#autopages)). To move them to the new config, each enabled kind is
a [page defined in config](#pages-defined-in-config) grouping the items by
that field, with `index: false` (only its group pages are written):

| `autopages:` | Grouping config |
|:--- |:--- |
| `tags: { enabled: true, layouts: [autopage_tags.html] }` | under `jekyll-spaceship: paginate:`, `pages: [{ permalink: /tag/, paginate: { group: { on: tags, permalink: "/tag/:group/", layout: autopage_tags, sort: none, slugify: none }, index: false } }]` |
| `categories: { enabled: true }` | `group: { on: categories, permalink: "/category/:group/" }` |
| `collections: { enabled: true }` | `group: { on: collection, permalink: "/collection/:group/" }` with `collections: [posts, docs]`, every collection by name (`all` leaves posts out) |
| `permalink: /tag/:tag` (`:cat`, `:coll`) | `permalink: "/tag/:group/"` |
| `title: 'Posts tagged with :tag'` | `title: "Posts tagged with :name"` (the name as written, not its slug) |
| `slugify: { mode: ascii }` | `slugify: ascii` (`none`, jekyll-paginate-v2's default: the name lower-cased) |
| `pagination:` front matter of the autopage layout | the page's `paginate:` options (`per_page`, `sort`) |
| no page at `/tag/` | `index: false`, or `overview: true` for a `/tag/` page listing the tags |

**jekyll-paginate's config** paginates your `index.html` (the one deepest in
the folders of `paginate_path`):

```yml
paginate: 5                 # posts per page
paginate_path: /page:num/   # later pages; Jekyll's default is /page:num
```

**jekyll-paginate-v2's config** paginates any page whose front matter enables
it, Markdown or HTML, in any folder. `pagination:` in `_config.yml` gives the
defaults, the page's `pagination:` overrides them:

```yml
# _config.yml
pagination:
  enabled: true
  per_page: 5
  permalink: /page/:num/
```

```yml
# front matter of blog/index.html
pagination:
  enabled: true
  category: news
```

`pagination: enabled: false` in `_config.yml` turns it off for the site,
autopages included.

| Option | Default | Meaning |
|:--- |:--- |:--- |
| `enabled` | `false` | Paginate this page (front matter). |
| `per_page` | `10` | Items per page. |
| `collection` | `posts` | Collection(s) to list: a name, a list, `a, b`, or `all` (every collection but posts). |
| `category` / `tag` / `locale` | | Only items with all of these categories / tags / locales (`a, b` or a list). The category `posts` is every item. |
| `sort_field` | `date` | Front matter field to sort by (any case); `parent:child` for nested fields. |
| `sort_reverse` | `true` | `true`: newest (largest) first. |
| `offset` | `0` | Items to skip at the start of the list. |
| `limit` | `0` | Most pages to make (0: all). |
| `permalink` | `/page:num/` | Later pages, relative to the page's folder (or its `permalink`). `:num` is the page number, `:max` the number of pages. |
| `title` | `:title - page :num` | Title of later pages (`:title`, `:num`, `:max`). The first page keeps its title. |
| `trail` | `before: 0`, `after: 0` | Pages listed in `paginator.page_trail` before and after the current one. |
| `indexpage` | | File name of the pages (`index` when not set). |
| `extension` | `html` | Extension of the pages' files. |
| `debug` | `false` | Log the options used for the page. |

With these configs, `paginator` has exactly the fields of the plugin whose
config is used, in the same order, as themes (Minimal Mistakes, for one)
check for fields to tell the plugins apart:

| Field | jekyll-paginate config | `pagination:` config |
|:--- |:---:|:---:|
| `posts`: the items of this page | ✓ | ✓ |
| `page`, `per_page`, `total_posts`, `total_pages` | ✓ | ✓ |
| `previous_page`, `next_page`: numbers, or `nil` | ✓ | ✓ |
| `previous_page_path`, `next_page_path` | ✓ | ✓ |
| `page_path`, `first_page`, `first_page_path`, `last_page`, `last_page_path` | | ✓ |
| `page_trail`: `num`, `path` and `title` of each page of the trail | | ✓ |

Paths don't include the `baseurl`, as with the plugins. Every path comes
from the same place, so the trail and the other paths always agree.

##### Autopages

jekyll-paginate-v2's `autopages:` make a paginated page set per tag,
category and collection, in the layout of each kind:

```yml
# _config.yml
autopages:
  enabled: true
  tags:
    layouts: [autopage_tags.html]
    title: 'Posts tagged with :tag'     # :cat for categories, :coll for collections
    permalink: /tag/:tag
    slugify: { mode: none }             # or raw, default, pretty, ascii, latin
  categories:
    enabled: false
```

| Kind | Default layout | Default title | Default permalink |
|:--- |:--- |:--- |:--- |
| `tags` | `autopage_tags.html` | `Posts tagged with :tag` | `/tag/:tag` |
| `categories` | `autopage_category.html` | `Posts in category :cat` | `/category/:cat` |
| `collections` | `autopage_collection.html` | `Posts in collection :coll` | `/collection/:coll` |

Every kind is on unless `enabled: false`, and makes pages only when its
layout exists. The layout's `pagination:` front matter overrides the site's
`pagination:` config for its pages (`per_page`, `sort_field`, ...), and its
`autopages:` front matter the title and permalink. Pages have
`page.autopages.display_name` (the name as first written) and the lower-cased name in
`page.pagination.tag` (`category`, `collection`), and `paginator` has
jekyll-paginate-v2's fields. They are made as grouping makes them: names
that differ only in case or surrounding spaces share a page, and names
with the same slug get unique URLs, with a warning.

##### Spaceship additions

The `pagination:` config has jekyll-paginate-v2's options and one more:

| Option | Meaning |
|:--- |:--- |
| `canonical_urls: true` | The first page keeps the page's own URL (e.g. `/blog.html`) and later pages are nested under it (`/blog/page2/`); otherwise the pages get jekyll-paginate-v2's URLs. |

Other filters and orders are in the `paginate:` config: items with any or
none of some categories or tags, any front matter field, dates
([`where`](#where)), and a collection's own order (`sort: none`). In
`pagination:`, an option jekyll-paginate-v2 doesn't have is named in a
warning, which points there, and ignored:

| Not in `pagination:` | With `paginate:` |
|:--- |:--- |
| `category_any: [a, b]`, `tag_none: c` | `where: { category: { any: [a, b] }, tag: { none: [c] } }` |
| `where: { author: ann }` | `where: { author: ann }` |
| `year: 2024`, `date_from`, `date_to` | `where: { date: { min: 2024-01-01, max: 2024-12-31 } }` |
| `sort_field: none` | `sort: none` |

##### Differences from the plugins

Spaceship differs from the plugins here:

- `paginator.page_path` and the `page_trail` paths no longer end with
  `index.html` (`/blog/page2/`, not `/blog/page2/index.html`), so they match
  the other paths; they lead to the same file. The pages' own URLs are
  unchanged; `canonical_urls` changes them.
- The first page of a page without a title stays without one; it used to get
  the site's title.
- With a single page, `paginator.last_page_path` is that page; it used to
  point to a later page that is never written.
- Without `sort_reverse`, items are listed newest first; set
  `sort_reverse: false` for the old order.
- `offset` skips the first items of the list as shown; with
  `sort_reverse: false` it used to drop the last ones.
- Collection items Jekyll doesn't publish (future items with `future: false`,
  `published: false`) are left out.
- Strings sort in natural, accent-aware order and `sort_field` matches field
  names in any case.
- Paginated Markdown pages are converted to HTML.
- `:num`, `:max` and `:title` are filled in once, everywhere in a `title` or
  `permalink`: a pattern can use one twice, and a page titled `Season :num`
  keeps its title (the plugin filled in only the first of each, and then the
  title's own).
- Two pages written to the same file stop the build with an error instead of
  overwriting one another.
- Bad config and empty lists log a warning instead of failing the build,
  and unknown options are named in a warning.
- A page with `pagination: enabled: true` is paginated without
  `pagination: enabled: true` in `_config.yml` too.
- `paginate:` and `pagination:` can be used together (jekyll-paginate-v2
  stopped with an error): `paginate:` paginates `index.html` unless its own
  `pagination:` front matter enables it.
- `debug: true` logs the page's options as one line, through Jekyll's logger.
- The pages are made before other plugins' generators run, so they come
  before those plugins' pages in `site.pages`.

With `autopages:`:

- A tag or category that only hidden items have gets no page; it used to
  get an empty one.
- A kind whose layout doesn't exist gets no pages, so a site can use one
  kind without turning the others off; a kind in the config without its
  layout is named in a warning.
- Titles use the name as written (`Posts tagged with C++`), not its
  lower-cased slug.
- URLs are escaped as Jekyll escapes them (`/tag/c%23/`,
  `/tag/machine%20learning/`), so names with `#`, spaces or other
  characters link to their page; the files are where they were.
- Layouts are found as Jekyll finds them, in folders of `_layouts` and in
  the theme; a layout in a folder is named by its path, `kinds/tag`.
- Names with the same slug (`C++` and `C#` with `slugify: default`) get
  unique URLs (`/tag/c/`, `/tag/c-2/`) and a warning instead of overwriting
  each other.
- `page_path`, the trail paths and, with a single page, `last_page_path`
  are as on other pages (above).

The deprecated `title_suffix` option is read as jekyll-paginate-v2 reads it:
only when `title` is not set, which its default always is.

<!-- #endregion paginate -->

### 24. Sitemap
<!-- #region sitemap -->

The sitemap processor writes `/sitemap.xml` and `/robots.txt`, as
jekyll-sitemap does, for search engines to find every page of the site. It
is not enabled by default: add `sitemap` to the processors you use.

```yml
url: https://example.com # needed for absolute URLs, as with jekyll-sitemap
jekyll-spaceship:
  processors:
    - defaults
    - sitemap
```

A site that has its own `sitemap.xml` or `robots.txt` (a page or a static
file) keeps it. A page or document with `sitemap: false` in its front matter
(or in `defaults:`) is left out.

#### Sitemap options

```yml
jekyll-spaceship:
  sitemap:
    robots: true    # write robots.txt, unless the site has one
    lastmod: auto   # auto, git or false
    include: []     # more URLs, and other sitemaps to reference
    split: none     # none, or sections: one sitemap per section
```

| Option | Default | |
|:--- |:--- |:--- |
| `robots` | `true` | Writes `/robots.txt` with a `Sitemap:` line, unless the site has its own. `false` writes none. |
| `lastmod` | `auto` | `auto`: `last_modified_at`, else the item's own date (a post's, a dated document's, or a page's `date:`), else a static file's modification time. `git`: `last_modified_at`, else the date of the last commit of the item's source file, else as `auto`. `false`: no `<lastmod>`. |
| `include` | `[]` | URLs to list too: absolute (`https://shop.example.com/`) or paths of the site (`/app/`). URLs ending with `.xml` or `.xml.gz` are other sitemaps: with any of them, `/sitemap.xml` becomes a sitemap index of the site's sitemap (`/sitemap-1.xml`) and those. |
| `split` | `none` | `sections`: `/sitemap.xml` becomes a sitemap index of one sitemap per section (below). `none` (or `false`): one sitemap. |

An unknown option or a bad value is named in a warning, which points to
`_config.yml`, and the default is used.

With `split: sections`, `/sitemap.xml` is a sitemap index of one sitemap per
section, for search engines to report on each section of the site apart:

```yml
jekyll-spaceship:
  sitemap:
    split: sections
```

| Section | Sitemap |
|:--- |:--- |
| Posts | `/sitemap-posts.xml` |
| Pages, static files and `include:` URLs | `/sitemap-pages.xml` |
| Each other collection with `output: true` | `/sitemap-<collection>.xml` |

A section with no URLs gets no sitemap, and one above 50,000 URLs is
numbered: `/sitemap-posts-1.xml`, `/sitemap-posts-2.xml`, and so on. The
index lists them in this order, each with the latest `<lastmod>` of its
URLs, then the `include:` sitemaps. Collection names are slugged as Jekyll
slugs them (`My_Docs` makes `/sitemap-my-docs.xml`); when two of them make
the same name, the second gets `-2`, with a warning. `robots.txt` still
points to `/sitemap.xml`.

With `lastmod: git`, the dates of all files come from one `git log` per
build, however many files the site has. A file that isn't committed falls
back to `auto`, and so does the whole site outside a git repository or in a
shallow clone, whose history would give every file the same date. CI
checkouts are shallow by default: on GitHub Actions, fetch the whole
history.

```yml
- uses: actions/checkout@v4
  with:
    fetch-depth: 0
```

#### What the sitemap lists

In this order: the documents of every collection with `output: true` (posts
included), the HTML pages, the HTML, XHTML and PDF static files, then the
`include:` URLs. URLs are absolute when the site has a `url`, start with
`baseurl`, end with `/` instead of `/index.html`, and are escaped as Jekyll
escapes them. They are the pages' canonical URLs, as the
[SEO processor](#seo-options) writes them: no double slash when `url` ends
with `/`, and no `.html` with its `canonical: { drop_html: true }`.

Left out:

- the 404 page, feeds, styles, scripts, images and other files that are not
  HTML or PDF;
- what Jekyll doesn't publish: items with `published: false`, and items
  dated in the future, pages included, unless the site sets
  `unpublished: true` or `future: true`;
- pages that ask not to be indexed: `noindex: true` or a `robots:` with
  `noindex` in the front matter, or a `<meta name="robots">` with `noindex`
  in the page's output (for example from its layout);
- redirects: pages with `redirect_to:` (jekyll-redirect-from) and the pages
  it makes;
- pages whose `canonical_url` is another URL: they are copies of that page.

Paginated pages, group pages and overview pages ([Pagination](#23-pagination))
are listed at the canonical URLs their
[search-friendly metadata](#search-friendly-page-metadata) gives them.
Sitemaps are filled in once every page is rendered, so the pages of other
plugins' generators are listed too.

A sitemap holds at most 50,000 URLs. A larger site gets a sitemap index at
`/sitemap.xml` and numbered sitemaps, `/sitemap-1.xml`, `/sitemap-2.xml`, and
so on, each with the latest `<lastmod>` of its URLs.

A site's own file at the path of a sitemap spaceship would write is never
overwritten: a numbered sitemap takes the next free number, and with
`split: sections` a section whose sitemap the site already has is left out,
each with a warning.

A `sitemap.xsl` in the site is linked as the sitemap's stylesheet.

#### Translations (hreflang)

Pages and documents that are translations of each other share a `ref:` (or
`translation_key:`), and each has its `lang:`:

```yml
# en/about.md                # fr/about.md
lang: en                     lang: fr
ref: about                   ref: about
```

Each translation lists all of them, itself included, as
`<xhtml:link rel="alternate" hreflang="..." href="..."/>`, for search
engines to show the page in the reader's language. Translations that are
left out (above) are not linked.

#### Migrating from jekyll-sitemap

Remove `jekyll-sitemap` from your Gemfile and from `plugins:` in
`_config.yml`, and add `sitemap` to the processors you use. The
files are written to the same places, with the same URLs in the same order
and the same `lastmod` values. While jekyll-sitemap is loaded, spaceship
writes no sitemap and logs how to switch.

Spaceship differs from jekyll-sitemap here:

- Items Jekyll doesn't publish or write are left out: a document dated in
  the future used to be listed at a URL that doesn't exist, and pages dated
  in the future are left out too.
- `noindex` pages, redirects and pages whose canonical URL is another page
  are left out (above).
- A page's own `date:` is its `lastmod` when it has no `last_modified_at`.
- A document without a date has no `lastmod`; on Jekyll 4 it used to get
  the time of the build, which changed on every build.
- A static file of a collection is listed at the URL it is written to, not
  at its source path (`/docs/file.pdf`, not `/_docs/file.pdf`).
- New: `include:`, `robots: false`, `lastmod: git` and `false`, hreflang
  alternates, `split: sections` and the sitemap index above 50,000 URLs.

`priority` and `changefreq` are not written: search engines ignore them.

**GitHub Pages** builds sites in safe mode with its own list of plugins, so
build with CI instead (see the [installation tip](#%EF%B8%8F-installation)).

<!-- #endregion sitemap -->

### 25. Feed
<!-- #region feed -->

The feed processor writes Atom feeds of the posts, as jekyll-feed does, from
the same `feed:` config, with the same feed and entry ids, so readers see
nothing new when a site switches. It is not enabled by default: add
`feed` to the processors you use.

```yml
url: https://example.com # needed for absolute URLs, as with jekyll-feed
title: My blog           # the feed's title (or name:)
jekyll-spaceship:
  processors:
    - defaults
    - feed
```

That writes `/feed.xml`, with the 10 newest posts. Put `{% feed_meta %}` in
the `<head>` of your layout for browsers and readers to find it (themes such
as minima already do); it writes the same `<link>` as jekyll-feed.
`{% feed_meta /feed/tags/ruby.xml %}` (or a variable, `{% feed_meta
page.feed %}`) links another feed of the site, titled as that feed is.
Without `feed` in the processors, `{% feed_meta %}` writes nothing, and the build says
so once.

A site that has its own file at a feed's path (a source file, a page with
that permalink or a static file) keeps it.

#### Feed options

jekyll-feed's options, read as it reads them:

```yml
feed:
  path: /feed.xml          # the posts' feed
  posts_limit: 10          # entries per feed
  excerpt_only: false      # true: no <content>, only the summary
  icon: /icon.png          # 1:1
  logo: /logo.png          # 2:1
  categories: [news]       # /feed/news.xml
  tags: true               # /feed/by_tag/<tag>.xml; or { only: [...], except: [...], path: /feed/by_tag/ }
  collections:             # /feed/<collection>.xml and /feed/<collection>/<category>.xml
    changes:
      path: /changes.atom
      categories: [fixes]
  disable_in_development: false
```

Front matter: `title`, `date`, `last_modified_at`, `description` (else the
excerpt) for the summary, `author` (a name, a map with `name`, `email` and
`uri`, or a key of `_data/authors.yml`; `authors:` uses the first),
`image` (or `image.path`), `lang`, `category`, `categories`, `tags`, and
`feed: { excerpt_only: true }` or `false` for one post. `feed: false`
leaves a document out of every feed. The site's `title` (or `name`),
`description`, `lang` and `author` describe the feed, and a
`feed.xslt.xml` in the site is linked as its stylesheet.

The processor's own options:

```yml
jekyll-spaceship:
  feed:
    safe: true      # feed-safe content
    groups: ~       # a feed per tag, category or any field
    feeds: []       # more feeds
    paged: false    # archives: true, or the entries per archive
```

| Option | Default | |
|:--- |:--- |:--- |
| `safe` | `true` | Makes each entry's content readable in feed readers ([Feed-safe content](#feed-safe-content)). `false` lists the content as jekyll-feed does. |
| `groups` | none | `tags`, `categories` or any field: a feed of the posts per value ([Group feeds](#group-feeds)). |
| `feeds` | `[]` | More feeds, of any collections, with `where` and `sort` ([More feeds](#more-feeds)). |
| `paged` | `false` | Archives of every feed ([Archived feeds](#archived-feeds)): `true` for `posts_limit` entries each, or a number. |

An unknown option or a bad value, in `feed:` or here, is named in a warning,
which points to `_config.yml`, and the default is used.

#### What the feeds list

The newest entries by date (`posts_limit`), as Jekyll publishes them: no
drafts (unless Jekyll shows them, `--drafts`), no posts or documents dated
in the future or with `published: false` (unless `future: true` or
`unpublished: true`), and no documents of a collection without `output`.
Entry ids, links, titles (with smart quotes), dates, authors, categories,
summaries and images are jekyll-feed's. The feed's `<updated>` is its newest
entry's, so a feed only changes when an entry does.

#### Feed-safe content

Feed readers run no script, drop styles and often ignore `xml:base`, so a
page made for browsers can show up broken or empty in a feed. Each entry's
content is the post as the page shows it, made safe for readers:

- `<script>`, `<style>` and `<link>` are removed, with the assets the
  processors add; `<noscript>` keeps its content;
- relative `href`, `src`, `srcset` and `poster` become absolute;
- diagrams (Mermaid, PlantUML, Kroki) keep their image; one inlined as SVG
  becomes a link to the post;
- math keeps its TeX source as text, and MathML stays; `\$` outside math
  and code becomes `$`;
- tabs become a heading per tab, followed by its content;
- maps and 3D models become a link to the post;
- alerts become quotes with their title in bold;
- emoji images become their characters;
- video and audio stay; embedded players become a link to the player, and
  script embeds (Gist, asciinema) a link to the post;
- code block titles become a bold line, and heading anchors are dropped.

The content goes through the same processors as the page, without the
layout, then each processor's feed fallback runs. A processor adds its own
with an `on_handle_feed(body, url)` method (`body`: the content's
`<body>`, `url`: the post's absolute URL); `Feed::Fallback.link` replaces
an element with a link. Results are kept in the [build
cache](#build-cache), and a post listed in several feeds is handled once.

A post without anything of the above is listed as jekyll-feed lists it,
apart from its relative URLs.

#### Group feeds

`groups:` writes a feed of the posts for each value of a field, titled
`<site title> | <value>`, using [pagination's grouping](#grouping-and-archives):

```yml
jekyll-spaceship:
  feed:
    groups: tags             # /feed/tags/<slug>.xml
    # or:
    groups:
      on: categories         # any field: tags, categories, author, series...
      path: /feed/:group.xml # :group is the slug, :name the value
      where: { none: [misc] }
```

Values are slugged as pagination slugs them: a tag with spaces, hyphens,
`#` or accents gets a feed (`Machine Learning` at
`/feed/tags/machine-learning.xml`, `café` at `/feed/tags/café.xml`); values
that differ only in case are one feed, named by its first spelling; and
values that slug the same (`C#` and `C`) get unique slugs (`c`, `c-2`) and a
warning. `slugify:` and the other options of a [group
level](#grouping-and-archives) apply.

jekyll-feed's `tags:` and `categories:` feeds keep their paths, and still
skip tags with other characters than letters, digits and `_` (the build log
names them).

#### More feeds

```yml
jekyll-spaceship:
  feed:
    feeds:
      - path: /feed/all.xml
        title: Everything
        collections: [posts, notes]      # default: posts
        where: { lang: en }              # pagination's where
        sort: -date                      # pagination's sort (default)
        limit: 20                        # default: posts_limit
        excerpt_only: false              # default: feed.excerpt_only
        groups: tags                     # /feed/all/<tag>.xml
        paged: false
```

`where` and `sort` are [pagination's](#where). A feed at the path of one of
jekyll-feed's replaces it: `path: /feed.xml` with `collections: [posts,
notes]` makes the main feed list both. Two other feeds at one path are
warned of, and the first is kept.

#### Archived feeds

With `paged:`, every feed gets archives (RFC 5005), for readers to fetch its
whole history: `/feed/archive/1.xml` holds the oldest entries by date
(whatever the feed's `sort`), `/feed/archive/2.xml` the next, and so on.
Only full archives are written, so an archive never changes; the feed lists its newest `posts_limit` entries,
and at least those no archive has yet. The feed links its newest archive
(`prev-archive`), and each archive the feed (`current`) and the archives
before and after it. Archives of two feeds can't share a path
(`/feed.xml` and `/feed.atom` both have `/feed/archive/`): the second feed's
are warned of and left out.

#### Migrating from jekyll-feed

Remove `jekyll-feed` from your Gemfile and from `plugins:` in
`_config.yml`, and add `feed` to the processors you use. The
`feed:` config, front matter and `{% feed_meta %}` stay as they are; the
feeds are written to the same paths, with the same ids, entries and links,
so readers see nothing new. While jekyll-feed is loaded, spaceship writes no
feed and logs how to switch.

Spaceship differs from jekyll-feed here:

- Content is [feed-safe](#feed-safe-content): its relative URLs are
  absolute, and scripts and styles are gone.
- The feed's `<updated>` is its newest entry's, not the time of the build.
- Documents Jekyll doesn't write are left out: one dated in the future, or
  of a collection without `output`, used to be listed at a URL that doesn't
  exist.
- A tag feed's title has its tag (`My blog | ruby`), as a category feed's
  has its category; it used to be the site title alone.
- A post's `feed: { excerpt_only: false }` wins over the site's
  `excerpt_only: true`, as documented; it used to be ignored.
- An author map without a `name` gives an empty name; the map used to be
  written as the name.
- URLs are escaped, so a feed with `&` in a URL is well-formed.
- A page or static file at a feed's path is kept too, not only a source
  file.
- New: `{% feed_meta <path> %}`, `feed: false`, [group feeds](#group-feeds),
  [more feeds](#more-feeds) and [archives](#archived-feeds).

JSON Feed and RSS are not written.

**GitHub Pages** builds sites in safe mode with its own list of plugins, so
build with CI instead (see the [installation tip](#%EF%B8%8F-installation)).

<!-- #endregion feed -->

### 26. SEO
<!-- #region seo -->

The SEO processor writes the tags search engines and link previews read, as
jekyll-seo-tag does, from the same config and front matter, through the same
`{% seo %}` tag, so themes such as minima need no change. It is not enabled
by default: add `seo` to the processors you use. Without it,
`{% seo %}` writes nothing, and the build says so once.

```yml
url: https://example.com # needed for canonical and absolute URLs
title: My blog
jekyll-spaceship:
  processors:
    - defaults
    - seo
```

```liquid
<head>
  {% seo %}
</head>
```

`{% seo %}` writes the `<title>`, the description, the canonical link, Open
Graph (`og:*`) and Twitter (`twitter:*`) tags, the author, prev / next links
of paginated pages, site verifications, hreflang links to translations and
the JSON-LD (schema.org) of the page. `{% seo title=false %}` leaves out the
`<title>`, for a theme that writes its own; `canonical=false` the canonical
link; `tagline=false` the tagline in the home page's title.

A theme without `{% seo %}` gets the tags too: once a page is rendered, the
tags its `<head>` is missing are added (see
[Filling the head](#filling-the-head)).

#### SEO options

```yml
jekyll-spaceship:
  seo:
    inject: true                  # fill the tags a <head> is missing
    separator: " | "              # between page and site title
    tagline: true                 # the tagline in the home page's title
    canonical:
      drop_html: false            # canonical URLs without .html
    fallbacks:
      description: true           # the excerpt's or first paragraph's text
      image: true                 # the first image of the content
    description_length: 160       # the most characters of a fallback description
    hreflang: true                # links to the page's translations
```

| Option | Default | |
|:--- |:--- |:--- |
| `inject` | `true` | Adds the tags a page's `<head>` is missing, and removes exact duplicates. `false`: only `{% seo %}` writes tags. |
| `separator` | `" \| "` | Between the page title and the site title (`About \| My blog`), and the title and its `title_category`. |
| `tagline` | `true` | The site's `tagline` (else its `description`) after the site title on pages without their own title, such as the home page (`My blog \| Notes from orbit`). `false`: the site title alone. |
| `canonical.drop_html` | `false` | Canonical URLs without `.html` (`/about` for `/about.html`), for servers that serve pages so (GitHub Pages, Netlify). The [sitemap](#24-sitemap) and the [pagination](#search-friendly-page-metadata) tags use the same URLs. |
| `fallbacks.description` | `true` | A page without a `description` gets the text of its excerpt, else of its first paragraph, cut at a word near `description_length` characters. `false`: the excerpt, else the site's description, as jekyll-seo-tag. |
| `fallbacks.image` | `true` | A page without an `image` gets the first image of its content, made absolute, for link previews. |
| `description_length` | `160` | The most characters of a fallback description (50 or more). |
| `hreflang` | `true` | `<link rel="alternate" hreflang="...">` to each translation of the page, itself included, with the [sitemap's convention](#translations-hreflang): pages sharing a `ref:` (or `translation_key:`), each with its `lang:`. Needs the site's `url`. |

An unknown option or a bad value is named in a warning, once per build,
which points to `_config.yml`, and the default is used.

#### Config and front matter

The keys are jekyll-seo-tag's, with its defaults:

| Where | Keys |
|:--- |:--- |
| `_config.yml` | `title` (or `name`), `tagline`, `description`, `url`, `baseurl`, `author`, `lang`, `locale`, `logo`, `social` (`name`, `links`, `fediverse`), `twitter` (`username`, `card`), `facebook` (`admins`, `publisher`, `app_id`), `webmaster_verifications` (`google`, `bing`, `alexa`, `yandex`, `baidu`, `facebook`) or `google_site_verification`, `seo_paginator_message` |
| front matter | `title`, `title_category`, `description`, `seo_description_max_words`, `image` (a path, or `path`, `width`, `height`, `alt`), `video` (a URL, or `url`, `secure_url`, `type`, `width`, `height`), `author` or `authors`, `date`, `last_modified_at`, `lang`, `locale`, `canonical_url`, `twitter` (`card`), `seo` (`name`, `type`, `links`, `date_modified`) |

- **Title**: the page's `title` and the site's title (`About | My blog`); a
  page without a title gets the site title and its tagline. Later pages of a
  paginator get "Page 2 of 5 for " in front (`seo_paginator_message`),
  unless their title has its number already, as [pagination's](#23-pagination)
  titles do. Markdown and HTML are stripped from titles and descriptions,
  and the text escaped.
- **Author**: the page's `author` (a name or a map), else the first of its
  `authors`, else the site's `author`; a name is looked up in
  `_data/authors.yml` for its `twitter`, `url` and the rest.
- **Author details** (JSON-LD): besides its `name`, `url` and `type`
  (`Person`, or `Organization`), an author's schema.org attributes are
  written: `sameAs` (its `links`, else its `social: links:`, as a list),
  `image` (made absolute), `email` (only when given), `jobTitle` (or
  `job_title`), `description` and `affiliation` (a name, or `name` and
  `url`: an `Organization`). Other keys (`twitter`, `fediverse`, ...) are
  left out of the JSON-LD.
- **Fediverse creator**: `<meta name="fediverse:creator">`, which Mastodon
  shows as the author of a shared link, is the author's `fediverse`, else
  the site's `social: fediverse:`. A handle is `@user@domain`; the first `@`
  may be left out. A handle of another form (a profile URL, ...) is named in
  a warning, once per build, and none is written.
- **Video**: a page's `video` (a URL, or a map) gives `og:video`,
  `og:video:secure_url` (the `secure_url`, else an `https` URL itself),
  `og:video:type` (the `type`, else from the extension: `.mp4`, `.m4v`,
  `.webm`, `.ogg`, `.ogv`), `og:video:width` and `og:video:height`, and a JSON-LD
  `VideoObject` as the page's `video`, with the page's title, description,
  image (`thumbnailUrl`) and date (`uploadDate`). A relative URL is made
  absolute, as an image's.
- **Image**: a path relative to the page, a path of the site or a URL; a map
  adds its `width`, `height` and `alt`. With an image, the Twitter card is
  `summary_large_image` unless the page's or site's `twitter: card:` says
  otherwise; without one, `summary`.
- **Type** (JSON-LD `@type`): `seo: type:`, else `WebSite` on the home page,
  `BlogPosting` for posts, and `WebPage` for every other page and document.
  An article type (`BlogPosting`, `Article`, `NewsArticle`, ...) is an
  `og:type` `article` with its published and modified times.
- **Canonical URL**: `canonical_url`, else the page's own URL, without
  `index.html`; absolute, with the site's `url` and `baseurl`.

```yml
# _config.yml
social:
  fediverse: "@blog@mastodon.social"  # the site's, for pages whose author has none

# _data/authors.yml
ann:
  name: Ann Author
  url: https://ann.example.com/
  fediverse: ann@fosstodon.org        # fediverse:creator @ann@fosstodon.org
  image: /img/ann.png
  job_title: Engineer
  affiliation: Spaceship Inc
  links:                              # JSON-LD sameAs
    - https://github.com/ann
    - https://fosstodon.org/@ann
```

```yml
# front matter of a page
author: ann
video: /media/launch.mp4              # or a map:
# video:
#   url: /media/launch.webm
#   width: 1280
#   height: 720
```

#### Filling the head

Once a page is rendered, the processor reads its `<head>` and adds the tags
it doesn't have: the description, canonical link, `og:*` and `twitter:*`
tags, JSON-LD, hreflang and prev / next links, and the rest of what
`{% seo %}` writes. A tag the head already has, the theme's or another
plugin's, is never changed:

- a `<meta>` counts by its `name` and its `property`; a theme's
  `og:description` alone gets the `twitter:description` it lacks;
- a head with its own `og:image` gets none of the image details
  (`og:image:width`, ...) of another image, one with its own `og:video`
  none of the video details, and one with its own `og:type` no article
  times;
- a JSON-LD script anywhere in the page is kept, and no other is added.

Two `<meta>` or `<link>` elements with the same attributes are one too many:
the second is removed. Redirects (`redirect_to:`) and pages without a
`<head>` are left alone, and so are pages with `jekyll-spaceship: false`.

#### Migrating from jekyll-seo-tag

Remove `jekyll-seo-tag` from your Gemfile and from `plugins:` in
`_config.yml`, and add `seo` to the processors you use. Nothing
else changes: `{% seo %}` stays, with the same options, keys and defaults,
and writes the same tags. While jekyll-seo-tag is loaded, its `{% seo %}`
writes the tags, spaceship only adds the ones it leaves out, and it logs how
to switch.

Spaceship differs from jekyll-seo-tag here, each a fix:

- A page without a `description` gets its excerpt's or first paragraph's
  text, cut near 160 characters; it used to get the site's description, so
  every such page had the same one, which search engines flag. A post's
  excerpt is cut too: a 100-word description is cut by search engines
  anyway. The home page and paginated pages keep the site's description.
- A page without an `image` gets its first image, so link previews have one.
- Collection documents and pages with a `date:` are `WebPage`s, not
  `BlogPosting`s and `og:type` `article`s; posts stay `BlogPosting`s. On
  Jekyll 4, a document without a date used to be published at the time of
  the build.
- The about page is a `WebPage`; only the home page is the `WebSite`.
- Every article type of `seo: type:` (`NewsArticle`, ...) is the main
  entity of its page (`mainEntityOfPage`), not only `BlogPosting`.
- JSON-LD text is plain text: `&` used to be written as `&amp;`, which
  JSON-LD readers show as is.
- An image with details is an `ImageObject`, as schema.org spells it.
- The JSON-LD `publisher` is the site (`social: name:`, else its title), not
  the author of the page.
- `twitter:creator` is an author's `twitter`, or a name that is a Twitter
  handle; a name with spaces (`@Ann Author`) is not one.
- The home page's title has the `tagline` even when the site has no
  `description`.
- A URL with a trailing `/` (`url: https://example.com/`) gives no double
  slash, and a relative `canonical_url` is made absolute (with the
  `baseurl`, unless it starts with it).
- New: `separator`, `tagline: false`, `canonical: { drop_html: true }`,
  hreflang links, the fallbacks, `fediverse:creator`, `og:video` and its
  `VideoObject`, the author's details in the JSON-LD, and the tags of
  themes without `{% seo %}`.

<!-- #endregion seo -->

### 27. Artwork
<!-- #region artwork -->

The artwork processor makes images for the pages of the site from templates:
a social card for link previews, a background and a thumbnail, and any image
of your own. Posts without an image get a card that sites such as X,
LinkedIn and Mastodon show when the post is shared, and themes get a picture
for headers and post lists. It is not enabled by default: add `artwork` to
the processors you use.

```yml
jekyll-spaceship:
  processors:
    - defaults
    - artwork
```

Each post then gets three artworks, each drawn from the post's title, with
colours of its own, in one of four [styles](#styles) or one of yours:

| Artwork | Size | Format | |
|:--- |:--- |:--- |:--- |
| `card` | 1200×630 | PNG | The title, the site's title and the date. It is the page's `og:image` and `twitter:image` when it has no image of its own, with the [SEO processor](#26-seo). Posts with an image (`image:` or an image in the content) get none. |
| `background` | 1920×1080 | SVG | A gradient and shapes, without text, for a header or a page background. |
| `thumbnail` | 400×400 | SVG | The title's initials, for post lists and archives. |

A layout reads them as `page.artwork.<name>`, with `url`, `width`,
`height`, `alt` (the title and the site's title) and `type`:

```liquid
{% if page.artwork.background %}
  <header style="background-image: url('{{ page.artwork.background.url | relative_url }}')">
{% endif %}

{% for post in site.posts %}
  <img src="{{ post.artwork.thumbnail.url | relative_url }}" alt="" width="80" height="80">
{% endfor %}
```

The files are written to `assets/artwork/<name>/`, named after their
content, so a page whose title, date or template changes gets a new file,
and pages with the same artwork share one. `page.image` is never set.

#### Styles

A style is how the artworks look. Four are built in:

| Style | |
|:--- |:--- |
| `aurora` | The default: a dark background lit by the page's colours, with light text. |
| `light` | A pale background, dark text and a bar of the page's colour. |
| `minimal` | One flat colour and big type, with nothing else. |
| `bold` | The page's colour in full, with large white type, or dark type on a light colour. |

```yml
jekyll-spaceship:
  artwork:
    style: light             # every artwork
    artworks:
      thumbnail:
        style: bold          # this artwork only
```

Every built-in style lays out by the artwork's size, so a card may be
1200×630, 1080×1080, 1080×1920, 1500×500 or 400×400, and mirrors for titles
in Arabic or Hebrew. An unknown style is named in a warning, once, and
`aurora` is used.

A style of your own is a folder of `_artwork/` in the site, with the
templates it changes; a missing one is taken from the built-in style of the
same name, else from `aurora`:

```text
_artwork/
  paper/
    card.svg          # the card; background.svg and thumbnail.svg are aurora's
    style.yml         # optional
```

```yaml
# _artwork/paper/style.yml
palette:
  background: '#fffbeb'
  foreground: '#292524'
  accent: '#b45309'
font_family: "Georgia, 'Noto Serif CJK SC', serif"
surface: background  # what the title sits on: background, or color (the page's colour)
title_size: 64       # the title's size and line height at 1200x630,
line_height: 78      # scaled to the artwork's size
char_width: 0.6      # a Latin character's width, in ems, to wrap the title
```

An artwork's own `template` wins over its style.

#### Colour

`color` is the colour of a page's artworks:

| `color` | |
|:--- |:--- |
| `seeded` | The default: a colour drawn from the page's title, the same in every build. |
| `brand` | `palette.accent`, the same on every page. |
| `'#e11d48'` | This colour (`#rgb` or `#rrggbb`). |

The other colours a template uses are drawn from it. Text is given a colour
that reads on what it sits on, at least 4.5:1 (WCAG AA): `bold` on a yellow
brand colour gets dark type, not white.

#### Rules

Rules give pages a look by their collection, categories, tags, layout or
path. The first rule whose keys all match a page is used:

```yml
jekyll-spaceship:
  artwork:
    style: light
    rules:
      - categories: [news]         # any of them
        style: bold
      - collections: [docs]
        layouts: [guide]
        style: minimal
        color: brand
      - path: '_posts/2023-*'      # a glob of the file's path
        color: '#64748b'
```

| Key | |
|:--- |:--- |
| `collections`, `categories`, `tags`, `layouts` | Lists: a page matches when it has any of them. |
| `path` | A glob of the page's path in the site (`_posts/2023-*`, `docs/**/*.md`). |
| `style`, `color`, `palette`, `font_family` | The look the rule gives. |

A page's look is taken from, the later winning:

1. the built-in defaults;
2. the style's `style.yml`;
3. the processor's settings (`style`, `color`, `palette`, `font_family`);
4. the artwork's settings (`artworks.card.style`...);
5. the first matching rule;
6. the page's front matter: `artwork: { style, color, palette }` for all its
   artworks, then `artwork: { card: { style } }` for one.

A `palette` is merged with the ones before it, a colour at a time.

#### Artwork options

```yml
jekyll-spaceship:
  artwork:
    output_dir: assets/artwork  # where the files are written
    command: null               # the converter; null: resvg, rsvg-convert or magick
    timeout: 30                 # seconds the converter may take for an image
    jobs: null                  # images converted at once; null: one per processor
    fonts: null                 # a folder of font files of the site, for the converter
    collections: [posts]        # the collections whose pages get artworks
    style: aurora               # aurora, light, minimal, bold, or a folder of _artwork/
    color: seeded               # seeded, brand, or a colour such as '#e11d48'
    palette: {}                 # background, foreground and accent over the style's
    date_format: null           # null: after the site's lang
    logo: null                  # an image of the site, shown with its title
    rules: []                   # looks by collection, category, tag, layout or path
    artworks:
      card:
        width: 1200
        height: 630
        format: png
        seo: true               # the og:image of pages without an image
        skip_if_image: true     # none for pages with an image
        show: [site, date]      # site, date, author and tags
        max_bytes: 300000       # warn of larger files
      background: { width: 1920, height: 1080, format: svg }
      thumbnail: { width: 400, height: 400, format: svg }
```

| Option | Default | |
|:--- |:--- |:--- |
| `output_dir` | `assets/artwork` | Where the files are written in the site, each artwork in a folder of its own. |
| `command` | `null` | The converter making PNG, JPEG or WebP files: a command (`rsvg-convert`), or a list with `{input}` (the SVG file), `{output}` (the image file), `{width}` and `{height}` where they go (`[resvg, '{input}', '{output}', --width, '{width}']`). `null`: the first of `resvg`, `rsvg-convert` and `magick` found on `PATH`. |
| `timeout` | `30` | Seconds the converter may take for an image before it is stopped. |
| `jobs` | `null` | How many images are converted at once. `null`: as many as the machine has processors. |
| `fonts` | `null` | A folder of the site with `.ttf`, `.otf`, `.ttc`, `.woff` or `.woff2` files, given to the converter (below). |
| `collections` | `[posts]` | The collections whose pages get artworks (`[posts, docs]`); `pages` is the site's HTML pages. An artwork's own `collections` replaces it. |
| `style` | `aurora` | The [style](#styles) of every artwork. |
| `color` | `seeded` | The [colour](#colour) of the pages' artworks. |
| `palette` | `{}` | Colours over the style's: `background`, `foreground` (text) and `accent`, each `#rgb` or `#rrggbb`. |
| `font_family` | the style's | The fonts of the text, with CJK and emoji fallbacks. |
| `date_format` | `null` | The date's [strftime](https://ruby-doc.org/core/Time.html#method-i-strftime) format (`'%Y-%m-%d'`). `null`: `Mar 9, 2024`, or as the site's `lang` (or `locale`) writes it for `zh`, `ja`, `ko`, `fr`, `de` and `es` (`2024年3月9日`, `9 mars 2024`...). Month names (`%B`, `%b`) follow the site's language. |
| `logo` | `null` | An SVG, PNG or JPEG file of the site (`/assets/logo.svg`), up to 512 KB, shown with the site's title on the card. |
| `rules` | `[]` | [Rules](#rules): looks by collection, category, tag, layout or path. |
| `artworks` | `card`, `background`, `thumbnail` | The artworks, by name. `false` turns one off (`background: false`). |

Each artwork has these settings:

| Setting | Default | |
|:--- |:--- |:--- |
| `template` | the style's | An SVG template of the site, with Liquid (below). Needed by an artwork of your own. |
| `style`, `color`, `palette`, `font_family` | | The look of this artwork, over the processor's. |
| `width`, `height` | `1200`, `630` | The size of the image, in pixels. |
| `format` | `svg` | `png`, `jpeg` (or `jpg`), `webp` or `svg`. PNG needs a converter, JPEG and WebP ImageMagick as well, unless it is the converter; without them, the artwork is written as PNG, or SVG. |
| `seo` | `false` | Makes the artwork the `og:image` of pages without an image (not SVG: link previews don't show it). |
| `skip_if_image` | `false` | Leaves out pages with an `image:` or an image in their content. |
| `image_background` | `false` | Draws the page's own `image:`, a file of the site, behind the artwork, under a veil of the style's colour that keeps the text readable. An artwork with `skip_if_image` has none to draw. |
| `show` | `[]` | What the card shows besides the title: `site`, `date`, `author` and `tags`. |
| `collections` | `collections` | The collections whose pages get this artwork. |
| `alt` | title – site title | The image's alt text, also its `og:image:alt`: a Liquid template (below), given `title`, `site`, `page`, `date_text`, `author`, `collection` and `description`. |
| `max_bytes` | `300000` for the card | A warning, once, when a file of the artwork is larger (the largest is named): link previews skip large images. `format: jpeg` or a simpler style makes smaller ones. `null`: no limit. |
| `wrap`, `max_lines` | the size's, `3` | The title's lines: at most `wrap` characters each (CJK characters and emoji count two; by default as many as fit the width), at most `max_lines`, the last ending with `…`. |

A bad setting is named in a warning (`artworks.card.width`,
`rules[0].color`), and the default is used.

Pages of a paginator, unpublished pages and pages dated in the future get
no artwork; drafts get theirs when they are built (`--drafts`). A page
without a title is drawn with its `slug`, or its file's name.

#### Front matter

```yml
artwork: false                 # no artwork for this page
```

```yml
artwork:
  background: false            # no background for this page
  card: /images/my-card.png    # this page's own card, used as it is
```

```yml
artwork:
  style: bold                  # every artwork of this page
  color: '#e11d48'
  thumbnail:
    style: minimal             # this artwork only
```

A file of the page's own is used as it is, and, for an artwork with `seo`,
as the page's `og:image` when it has no image.

#### Custom artworks

An artwork of your own is an SVG file of the site rendered with Liquid, such
as `_artwork/hero.svg`:

```yml
jekyll-spaceship:
  artwork:
    artworks:
      hero:
        template: _artwork/hero.svg
        width: 1600
        height: 500
        format: png
        collections: [posts, docs]
```

```liquid
<svg xmlns="http://www.w3.org/2000/svg" width="{{ width }}" height="{{ height }}">
  <rect width="100%" height="100%" fill="{{ surface }}"/>
  <text x="{{ layout.x }}" y="{{ layout.title_top }}" font-size="{{ layout.title_size }}" fill="{{ text_color }}">
    {% for line in lines %}<tspan x="{{ layout.x }}" dy="{% if forloop.first %}0{% else %}{{ layout.line_height }}{% endif %}">{{ line }}</tspan>{% endfor %}
  </text>
  <text x="{{ layout.x }}" y="440" font-size="28" fill="{{ muted_color }}">{{ date_text }}</text>
</svg>
```

A template gets these variables, with their text already XML-escaped:

| Variable | |
|:--- |:--- |
| `title`, `lines`, `initials` | The page's title, the title in lines (`wrap`, `max_lines`), and its initials. |
| `title_lines` | The lines as `text` and `fit_width`: the width to squeeze a line to with `textLength`, for a line that may not fit it, else nil. |
| `site.title`, `site.description` | The site's. |
| `date`, `date_text`, `author`, `tags`, `categories` | The page's; `date_text` is the date as `date_format` writes it. |
| `description` | The page's `description`, as plain text of up to 160 characters. |
| `collection` | The page's collection (`posts`, or `pages` for a page). |
| `page` | The page's front matter: its text, numbers, yes/no values, dates and lists of text (not `content`). |
| `width`, `height` | The artwork's size. |
| `layout.scale`, `layout.pad`, `layout.pad_y`, `layout.top`, `layout.bottom`, `layout.head_y`, `layout.meta_y`, `layout.title_size`, `layout.line_height`, `layout.title_top`, `layout.x`, `layout.end_x`, `layout.wrap` | A 1200×630 design scaled to the artwork's size: the safe area's margins and edges, the baselines of the site's line and the date's, the title's size, line height and first baseline (centred), where text starts and ends, and the line width. |
| `rtl`, `dir` | Whether the title reads right to left, and `rtl` or `ltr`. |
| `style`, `color_mode`, `palette.background`, `palette.foreground`, `palette.accent`, `font_family` | The look: its style, `seeded`, `brand` or `hex`, the palette and the fonts. |
| `seed.color`, `seed.color2`, `seed.color3`, `seed.dark`, `seed.hue`, `seed.angle` | The page's colour and colours drawn from it (`#rrggbb`), and angles. |
| `seed.shapes` | Three shapes, each with `x`, `y` (from 0 to 1) and `r` (from 0.2 to 0.6), to place things. |
| `surface`, `surface2` | What the title sits on, and a second shade of it. |
| `text_color`, `muted_color` | Text reading on `surface` at 4.5:1 or more, and a fainter one still reading. |
| `on_color`, `mark_color`, `tint` | Large text reading on `seed.color`; `seed.color` seen on `surface` (3:1); `surface` tinted with `seed.color`. |
| `logo.href`, `image.href`, `image.opacity` | The `logo` and, with `image_background`, the page's image, as data URIs, and the veil's opacity. |
| `show.site`, `show.date`, ... | The items of `show`. |
| `raw.title`, `raw.site.title`, ... | Every variable above, not escaped, for filters that change text; escape the result with `xml`. |

Some link previews (WhatsApp, Telegram, Slack) crop a card to its centre.
The built-in cards keep their text and logo inside a centred safe area,
`layout.pad` from the sides and `layout.pad_y` from the top and bottom
(100 and 65 on 1200×630, about 1000×500), and let only decoration bleed
past it; a template of your own can do the same with `layout.x`,
`layout.end_x`, `layout.top`, `layout.bottom`, `layout.head_y` (the site's
line) and `layout.meta_y` (the date's). Fonts differ between machines, so
a title line that may not fit its width comes with `fit_width` in
`title_lines`, for `textLength` to squeeze it instead of letting it spill:

```liquid
{% for line in title_lines %}
  <tspan x="{{ layout.x }}" y="{{ forloop.index0 | times: layout.line_height | plus: layout.title_top }}"
    {% if line.fit_width %}textLength="{{ line.fit_width }}" lengthAdjust="spacingAndGlyphs"{% endif %}>{{ line.text }}</tspan>
{% endfor %}
```

Liquid's filters and Jekyll's work in templates. As the values are
already escaped, a filter that changes text (`upcase`, `truncate`) takes
the raw value, and `xml` (or `escape_xml`) escapes what it gives:

```liquid
<text>{{ raw.title | upcase | xml }}</text>
```

An artwork's `alt` is a template too, given plain text:

```yml
jekyll-spaceship:
  artwork:
    artworks:
      card:
        alt: '{{ title }} by {{ author }}'
```

The built-in styles are in
the gem's `lib/jekyll-spaceship/assets/artwork/` folder, to start from.

Only files of the site's source are embedded (no URLs, no `..`, no links
leading out of it, no hidden files or files the site's `exclude` leaves
out), checked to be PNG, JPEG or SVG by their content, up to 5 MB.

#### Converting to PNG

Link previews need PNG or JPEG. The processor converts SVG with a converter
found on `PATH`: [resvg](https://github.com/linebender/resvg),
`rsvg-convert` (librsvg) or `magick` (ImageMagick), run without a shell, a
few images at once (`jobs`). A converted image is kept in Jekyll's cache
folder (`.jekyll-cache`), so pages that didn't change are not converted
again, with `jekyll serve` and `--incremental` too. Without a converter,
the build says so once, PNG artworks are written as SVG and the card is not
used as the `og:image`. JPEG and WebP need `magick`, which converts the PNG
of the others.

| System | Install |
|:--- |:--- |
| macOS | `brew install librsvg` or `brew install resvg` |
| Debian, Ubuntu | `sudo apt-get install librsvg2-bin` |
| Windows | `winget install ImageMagick.ImageMagick` |

The text is drawn with the fonts of the machine that builds the site, so a
card may look different, or lose its Chinese, Arabic or emoji characters,
on another machine. For the same images everywhere, commit fonts to the
site and name their folder in `fonts`:

```yml
jekyll-spaceship:
  artwork:
    fonts: assets/fonts       # e.g. Inter and Noto Sans SC .ttf or .otf files
    font_family: "Inter, 'Noto Sans SC', sans-serif"
```

resvg is given the folder (`--use-fonts-dir`); `rsvg-convert` and `magick`
a fontconfig file naming it, for their command only. A font file that
changes makes the images again. On CI (`CI` set), a title with CJK,
right-to-left or emoji characters and no `fonts` gets a warning.

#### GitHub Actions

GitHub Pages' own build doesn't run plugins such as this one, so build the
site with GitHub Actions. Install a converter and fonts, or commit fonts
and set `fonts`, before the build:

```yml
- run: sudo apt-get install -y librsvg2-bin fonts-noto-cjk fonts-noto-color-emoji
```

A whole workflow:

```yml
name: Pages
on:
  push:
    branches: [main]
permissions:
  contents: read
  pages: write
  id-token: write
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - run: sudo apt-get install -y librsvg2-bin fonts-noto-cjk fonts-noto-color-emoji
      - uses: ruby/setup-ruby@v1
        with:
          bundler-cache: true
      - uses: actions/cache@v4
        with:
          path: .jekyll-cache
          key: jekyll-${{ github.sha }}
          restore-keys: jekyll-
      - run: bundle exec jekyll build
        env:
          JEKYLL_ENV: production
      - uses: actions/upload-pages-artifact@v3
  deploy:
    needs: build
    runs-on: ubuntu-latest
    environment:
      name: github-pages
      url: ${{ steps.deployment.outputs.page_url }}
    steps:
      - id: deployment
        uses: actions/deploy-pages@v4
```

Caching `.jekyll-cache` keeps converted images between builds.

<!-- #endregion artwork -->

<!-- #endregion usage -->

## 💎 Credits
<!-- #region credits -->

- [Jekyll](https://github.com/jekyll/jekyll) - A blog-aware static site generator in Ruby.
- [Octicons](https://github.com/primer/octicons) - GitHub's icons, used in alerts (MIT License).
- [Obsidian](https://help.obsidian.md/callouts) - The callout syntax: custom titles, folding and the callout types with their aliases.
- [MultiMarkdown](https://fletcher.github.io/MultiMarkdown-6) - Lightweight markup processor to produce HTML, LaTeX, and more.
- [markdown-it-multimd-table](https://github.com/RedBug312/markdown-it-multimd-table) - Multimarkdown table syntax plugin for markdown-it markdown parser.
- [jmoji](https://github.com/jekyll/jemoji) - GitHub-flavored emoji plugin for Jekyll.
- [jekyll-target-blank](https://github.com/keithmifsud/jekyll-target-blank) - Automatically opens external links in a new browser for Jekyll Pages, Posts and Docs.
- [jekyll-loading-lazy](https://github.com/gildesmarais/jekyll-loading-lazy) - Automatically adds loading="lazy" to img and iframe tags to natively load lazily.
- [mermaid](https://github.com/mermaid-js/mermaid) - Generation of diagram and flowchart from text in a similar manner as markdown.
- [Kroki](https://kroki.io) - Creates diagrams from textual descriptions, used by the Kroki processor.
- [Leaflet](https://leafletjs.com) - An open-source JavaScript library for mobile-friendly interactive maps.
- [TopoJSON Client](https://github.com/topojson/topojson-client) - Manipulate TopoJSON and convert it to GeoJSON.
- [three.js](https://threejs.org) - A JavaScript 3D library, used to view STL models.
- [PyMdown Extensions](https://facelessuser.github.io/pymdown-extensions/) - The keys syntax and key names of the keyboard keys.
- [Material for MkDocs](https://squidfunk.github.io/mkdocs-material/) - The content tabs syntax.

<!-- #endregion credits -->

## 🔫 Contributing

Issues and Pull Requests are greatly appreciated. If you've never contributed to an open source project before I'm more than happy to walk you through how to create a pull request.

You can start by [opening an issue](https://github.com/jeffreytse/jekyll-spaceship/issues/new/choose) describing the problem that you're looking to resolve and we'll go from there.

See [CONTRIBUTING.md](CONTRIBUTING.md) for how to work on the plugin. Please run the tests before sending a change:

```sh
bundle exec rspec
```

This runs the unit specs, the specs that build real Jekyll sites and the
snapshot specs of the fixture site. See [CONTRIBUTING.md](CONTRIBUTING.md)
for running a subset or testing against Jekyll 3.

## 🌈 License
<!-- #region license -->

This plugin is licensed under the [MIT license](https://opensource.org/licenses/mit-license.php) © Jeffrey Tse.
<!-- #endregion license -->
