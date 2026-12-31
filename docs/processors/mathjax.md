---
title: "MathJax"
description: "Write LaTeX math with dollars or brackets; MathJax is only loaded on pages that have math."
---

# MathJax

::: info Processor
`mathjax`, on by default.
:::

<Unreleased since="0.11.0">

The `dollars` options, and loading MathJax only once on pages whose layout already loads it.

**Breaking:** a single `$` follows the Pandoc rule, so prices such as `$5` stay text and `$ x $`, with whitespace just inside, is no longer math. Set `dollars.allow_space` or `dollars.allow_digits` to keep the old behaviour.

</Unreleased>

<!--@include: ../../README.md#mathjax-->
