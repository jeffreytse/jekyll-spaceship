---
title: "Getting Started"
description: "Add jekyll-spaceship to a Jekyll site and write your first table, formula, diagram and alert, in about five minutes."
---

# Getting Started

This tutorial is for people trying Jekyll Spaceship for the first time.
You will add the plugin to a Jekyll site and write a few things plain
Markdown can't do. You need a Jekyll site built with Bundler.

## 1. Add the plugin

Add the gem to your site's `Gemfile`:

```ruby
group :jekyll_plugins do
  gem 'jekyll-spaceship'
end
```

and to `plugins` in `_config.yml`:

```yaml
plugins:
  - jekyll-spaceship
```

Then run `bundle install`, and start the site with
`bundle exec jekyll serve`.

::: tip Deploying to GitHub Pages?
GitHub Pages only runs its own set of plugins. Build the site in CI
instead, as [Installation](./installation) explains.
:::

## 2. Write a table with merged cells

Put this in any page or post:

```markdown
| Planet  | Moons | Rings |
| :------ | ----: | :---: |
| Mercury | none          ||
| Saturn  | 146   | yes   |
| ^^      | Titan is the largest ||
```

`||` makes a cell span two columns, and `^^` joins a cell with the one
above. See [Tables](/processors/table) for multiline and headerless rows,
alignment and attributes.

## 3. Write some math

```markdown
When $a \ne 0$, there are two solutions to $ax^2 + bx + c = 0$:

$$x = {-b \pm \sqrt{b^2-4ac} \over 2a}$$
```

MathJax is only added to pages that have math. See
[MathJax](/processors/mathjax).

## 4. Draw a diagram

````markdown
```mermaid!
graph LR
  Markdown --> Jekyll --> Spaceship --> HTML
```
````

The same works with `plantuml!`, and with Kroki for Graphviz, D2 and more.
See [Mermaid](/processors/mermaid), [PlantUML](/processors/plantuml) and
[Kroki](/processors/kroki).

## 5. Embed a video and add an alert

```markdown
![](https://www.youtube.com/watch?v=Ptk_1Dc2iPY)

> [!TIP]
> A plain link to a video, a song or a Gist becomes a player.
```

See [Media](/processors/media) and [Alerts](/processors/alert).

## Next steps

- Choose the processors that run, and turn on the ones that are off by
  default, such as `sitemap`, `feed` and `seo`:
  [Configuration](./configuration).
- Browse the processors in the sidebar.
