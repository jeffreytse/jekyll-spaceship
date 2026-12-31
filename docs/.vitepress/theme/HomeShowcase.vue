<script setup lang="ts">
import { data } from './stars.data'

const short = (n: number | null) =>
  n === null
    ? null
    : n >= 1_000_000
      ? `${(n / 1_000_000).toFixed(1).replace(/\.0$/, '')}M`
      : n >= 1000
        ? `${(n / 1000).toFixed(1).replace(/\.0$/, '')}k`
        : String(n)

const stars = short(data.stars)
const downloads = short(data.downloads)
</script>

<template>
  <section class="showcase">
    <p class="proof">
      <a v-if="stars" href="https://github.com/jeffreytse/jekyll-spaceship/stargazers">★ {{ stars }} stars on GitHub</a>
      <span v-if="stars" class="sep" aria-hidden="true">·</span>
      <a v-if="downloads" href="https://rubygems.org/gems/jekyll-spaceship">{{ downloads }} downloads on RubyGems</a>
      <span v-if="downloads" class="sep" aria-hidden="true">·</span>
      <span>Jekyll 3.6 to 4</span>
      <span class="sep" aria-hidden="true">·</span>
      <span>MIT licensed</span>
    </p>
  </section>
</template>

<style scoped>
.showcase {
  max-width: 1152px;
  margin: 0 auto;
  padding: 0 24px 40px;
}
@media (min-width: 640px) {
  .showcase { padding: 0 48px 48px; }
}
@media (min-width: 960px) {
  .showcase { padding: 0 64px 56px; }
}
.proof {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 4px 6px;
  font-size: 15px;
  color: var(--vp-c-text-2);
}
.proof a {
  color: var(--vp-c-text-1);
  font-weight: 500;
  text-decoration: none;
}
.proof a:hover {
  color: var(--vp-c-brand-1);
}
.sep {
  margin: 0 4px;
}
</style>
