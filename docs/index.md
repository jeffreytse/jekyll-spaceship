---
layout: home
title: Jekyll Spaceship
titleTemplate: Everything plain Markdown is missing, for Jekyll
description: jekyll-spaceship is a Jekyll plugin for tables, math, diagrams, media, emoji, alerts, tabs, pagination, sitemaps, feeds and SEO, with the syntax you already know.

hero:
  name: Jekyll Spaceship
  text: Everything plain Markdown is missing, for Jekyll
  tagline: A minimalistic, powerful and extremely customizable Jekyll plugin. One gem, with every part a processor you can turn on or off.
  image:
    light: /logo.svg
    dark: /logo-dark.svg
    alt: Jekyll Spaceship
  actions:
    - theme: brand
      text: Get started
      link: /guide/getting-started
    - theme: alt
      text: GitHub
      link: https://github.com/jeffreytse/jekyll-spaceship

features:
  - icon: 📊
    title: Tables that span cells
    details: Colspan, rowspan, multiline and headerless rows, cell alignment, and Markdown and attributes in cells.
    link: /processors/table
    linkText: Tables
  - icon: 🧮
    title: MathJax
    details: "LaTeX math with <code>$…$</code> and <code>$$…$$</code>. MathJax is only loaded on pages that have math."
    link: /processors/mathjax
    linkText: Math
  - icon: 🌱
    title: PlantUML, Mermaid and Kroki diagrams
    details: Diagrams from code blocks, from a server or rendered at build time, with Graphviz, D2, BPMN, Vega-Lite and more through Kroki.
    link: /processors/mermaid
    linkText: Diagrams
  - icon: 🎬
    title: Media from a plain link
    details: YouTube, Vimeo, Spotify, SoundCloud, Gists, CodePen, Loom and more, privacy-friendly and lazy, and video and audio files.
    link: /processors/media
    linkText: Media
  - icon: 😄
    title: Emoji
    details: "GitHub's <code>:shortcodes:</code>, as Unicode characters or images, never inside code."
    link: /processors/emoji
    linkText: Emoji
  - icon: 💡
    title: Alerts and tabs
    details: "GitHub alerts and Obsidian callouts with titles and folding, and MkDocs-style content tabs without JavaScript."
    link: /processors/alert
    linkText: Alerts
  - icon: 📄
    title: Pagination
    details: Posts and collections with clean URLs, archives by tag or any field, and Load more; replaces jekyll-paginate and jekyll-paginate-v2.
    link: /processors/paginate
    linkText: Pagination
  - icon: 🛰️
    title: Sitemap, feed and SEO
    details: A sitemap and robots.txt, feeds per tag or category, and SEO tags; replaces jekyll-sitemap, jekyll-feed and jekyll-seo-tag.
    link: /processors/sitemap
    linkText: Site
  - icon: 🖼️
    title: Images and artwork
    details: Sizes of local images, lazy loading and fetch priority, figures from image titles, and social cards and thumbnails made for each post.
    link: /processors/artwork
    linkText: Artwork
  - icon: 🏷️
    title: Code block titles
    details: "A title bar on any code block with <code>title=\"…\"</code>."
    link: /processors/code
    linkText: Code titles
  - icon: 🛠️
    title: Modify any element
    details: Add attributes, styles, children and wrappers to any element of the page with CSS selectors.
    link: /processors/element
    linkText: Elements
  - icon: 🩹
    title: Markdown polyfill
    details: "<code>==highlight==</code>, escaped ordered lists, and Markdown inside HTML blocks."
    link: /processors/polyfill
    linkText: Polyfill
---

<div class="home-section">

## Why Spaceship?

<div class="why-grid">
<div>

### Syntax you already know

GitHub alerts, MkDocs tabs, Obsidian callouts and wiki links,
MultiMarkdown tables and PyMdown keys: write as you do elsewhere, and
Jekyll renders it.

[All features →](/guide/what-is-spaceship#features)

</div>
<div>

### One plugin, your choice

Every part is a processor you can turn on or off, for the site or a single
page. Sitemaps, feeds and SEO tags replace three other plugins.

[Choose processors →](/guide/configuration)

</div>
<div>

### Fast builds

None of it needs JavaScript at build time. Unchanged pages come from the
build cache, and large sites can be processed on every core.

[Build cache →](/reference/configuration#build-cache)

</div>
</div>

## Install {#install}

Add the gem to your site, run `bundle install`, and build as usual.
[Requirements and GitHub Pages →](/guide/installation)

::: code-group

```ruby [Gemfile]
group :jekyll_plugins do
  gem 'jekyll-spaceship'
end
```

```yaml [_config.yml]
plugins:
  - jekyll-spaceship
```

:::

<p class="next-cta">
New to Spaceship? <a href="/guide/getting-started">Take the 5-minute tour →</a>
</p>

</div>
