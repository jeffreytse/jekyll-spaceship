import { h } from 'vue'
import DefaultTheme from 'vitepress/theme'
import type { Theme } from 'vitepress'
import HomeShowcase from './HomeShowcase.vue'
import Unreleased from './Unreleased.vue'
import './style.css'

export default {
  extends: DefaultTheme,
  // Install line and proof line between the hero and the feature cards.
  Layout: () => h(DefaultTheme.Layout, null, { 'home-features-before': () => h(HomeShowcase) }),
  enhanceApp: ({ app }) => {
    app.component('Unreleased', Unreleased)
  },
} satisfies Theme
