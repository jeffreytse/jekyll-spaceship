---
title: "CSP Hashes"
description: "The inline scripts and styles jekyll-spaceship adds, and the hashes a Content-Security-Policy can allow them by."
---

# CSP Hashes

A few processors add an inline `<script>` or `<style>` to the pages that
need it. With a `Content-Security-Policy` that doesn't allow
`'unsafe-inline'`, allow each one by its hash, for example:

```
Content-Security-Policy: script-src 'self' 'sha256-…'; style-src 'self' 'sha256-…'
```

The hashes below are for the default configuration.

## MathJax

<Unreleased since="0.11.0">

The MathJax config script and its hash.

</Unreleased>

<!--@include: ../../README.md#csp-mathjax-->

See [MathJax](/processors/mathjax).

## Media

<Unreleased since="0.11.0">

The click-to-load facade and its script.

</Unreleased>

<!--@include: ../../README.md#csp-media-->

See [Media](/processors/media).

## Code Block Titles

<Unreleased since="0.11.0">

Code block titles and their stylesheet.

</Unreleased>

<!--@include: ../../README.md#csp-code-->

See [Code Block Titles](/processors/code).

## Pagination

<Unreleased since="0.11.0">

The pagination processor, with its "Load more" script and stylesheet.

</Unreleased>

<!--@include: ../../README.md#csp-pagination-->

See [Pagination](/processors/paginate).
