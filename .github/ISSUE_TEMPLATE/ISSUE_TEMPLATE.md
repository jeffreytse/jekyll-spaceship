---
name: 🐞 Bug
about: File a bug/issue
title: "[BUG] <title>"
labels: bug
assignees: ""
---

<!-- ISSUES NOT FOLLOWING THIS TEMPLATE WILL BE CLOSED AND DELETED -->

<!--
TIP: Please search to see if an issue already exists for the bug you encountered.
-->

<!-- TIP: Hit 'Preview' for a more readable version of this template -->

## General information

<!--
Please report the following information as possible as you can:

- Jekyll Spaceship version: 0.x.x (`bundle info jekyll-spaceship`)
- Jekyll version: 4.x.x (`bundle exec jekyll -v`)
- Ruby version: 3.x.x (`ruby -v`)
- Operating system: (e.g. Ubuntu 24.04, macOS 15.2, Windows 11, other?)
- Build environment: (e.g. local, GitHub Actions, Netlify, Vercel, other?)
- Theme: (e.g. minima, jekyll-theme-yat, just-the-docs, other?)
- Markdown converter: (kramdown is the default; GFM parser, CommonMark, other?)
-->

## Configuration

<!--
Please paste the jekyll-spaceship part of your _config.yml, and the other
Jekyll plugins you use (the `plugins` list or the :jekyll_plugins group in
your Gemfile). If the page's front matter sets `jekyll-spaceship`, add that
too.
-->

```yaml

```

## Basic examination

<!-- Check all that apply [x] -->

- [ ] I have read through the [README](https://github.com/jeffreytse/jekyll-spaceship) page
- [ ] I have the latest version of jekyll-spaceship
- [ ] I have found the processor at fault: the problem goes away when only it
      is removed from `jekyll-spaceship.processors` in _config.yml
      <!-- if so, say which one (e.g. table-processor) -->
- [ ] I can reproduce it with a minimal site: a new `jekyll new` site with
      jekyll-spaceship as its only extra plugin
      <!-- if not, say which theme, plugin or setting is needed to reproduce it -->

## Problem description

<!-- This is a summary description on the problem -->

## Reproduction steps

<!--
Please give the smallest Markdown (or HTML) that shows the problem, as you
wrote it in the page, e.g.

1. Create `_posts/2025-01-01-test.md` with the Markdown below
2. Run `bundle exec jekyll build`
3. Open `_site/2025/01/01/test.html`
-->

1.
2.
3.

````markdown

````

## Expected behavior

<!--
What should the page show, or what HTML should be generated? For syntax
borrowed from elsewhere (GitHub alerts, MkDocs tabs, Kroki...), what does
the original render?
-->

## Actual behavior

<!--
What happens instead? Please include the generated HTML for the part that is
wrong (from the _site folder), and any error or warning printed by
`bundle exec jekyll build --trace`.
-->

## Screenshots

<!-- Optional: a screenshot for rendering or styling problems. -->
