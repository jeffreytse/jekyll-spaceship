---
title: "Configuration"
description: "Choose which processors run, add the ones that are off by default, and configure them under jekyll-spaceship in _config.yml."
---

# Configuration

Everything is set under `jekyll-spaceship:` in `_config.yml`. Each
processor has a section of its own, named after it, with the options its
page describes. Every option and its default value is listed in the
[configuration reference](/reference/configuration).

## Processors

<Unreleased since="0.11.0">

`defaults` in the `processors` list, names without the `-processor` suffix,
and the `sitemap`, `feed`, `seo`, `paginate` and other new processors.

</Unreleased>

<!--@include: ../../README.md#processors-option-->

## Per-page processors

<Unreleased since="0.11.0">

Turning the plugin off, or choosing processors, in a page's front matter.

</Unreleased>

<!--@include: ../../README.md#per-page-processors-->
