import { readFileSync, readdirSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { defineConfig } from 'vitepress'

const docs = resolve(__dirname, '..')
const readmeText = readFileSync(resolve(docs, '../README.md'), 'utf8')
const readme = readmeText.split(/\r?\n/)

const repo = 'https://github.com/jeffreytse/jekyll-spaceship'
const hostname = 'https://jekyll-spaceship.jeffreytse.net'

// The gem's version, read from its source so it never needs updating here.
// Unreleased.vue compares against it.
const version = (() => {
  const source = readFileSync(resolve(docs, '../lib/jekyll-spaceship/version.rb'), 'utf8')
  const match = source.match(/VERSION = ["']([^"']+)["']/)
  if (!match) throw new Error('VERSION not found in lib/jekyll-spaceship/version.rb')
  return match[1]
})()

// Markdown pages of the site, without node_modules and VitePress' own folder.
function pages(dir = docs, prefix = ''): string[] {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    if (entry.name === 'node_modules' || entry.name.startsWith('.')) return []
    const path = prefix + entry.name
    if (entry.isDirectory()) return pages(join(dir, entry.name), path + '/')
    return path.endsWith('.md') ? [path] : []
  })
}

const includeRE = /<!--@include: [./]*README\.md#([\w-]+)-->/g

// Lines of a README region, as [line number, text].
function region(name: string): [number, string][] | null {
  const start = readme.indexOf(`<!-- #region ${name} -->`)
  const end = readme.indexOf(`<!-- #endregion ${name} -->`)
  if (start === -1 || end === -1) return null
  return readme.slice(start + 1, end).map((text, i) => [start + 1 + i, text])
}

// Fail fast when a page includes a README region that no longer exists:
// VitePress 1.x would silently include the whole README instead.
const missing: string[] = []
for (const file of pages()) {
  const page = readFileSync(join(docs, file), 'utf8')
  for (const [, name] of page.matchAll(includeRE))
    if (!region(name)) missing.push(`${file}: README.md has no region "${name}"`)
}
if (missing.length) throw new Error(`Missing README regions:\n  ${missing.join('\n  ')}`)

// ATX headings outside code blocks, as [index, level, plain text].
function headings(lines: string[]): [number, number, string][] {
  const found: [number, number, string][] = []
  let fence: string | null = null
  lines.forEach((line, i) => {
    const f = line.match(/^\s*(`{3,}|~{3,})(.*)$/)
    if (f && !(f[1][0] === '`' && f[2].includes('`'))) {
      if (fence === null) fence = f[1]
      else if (f[1][0] === fence[0] && f[1].length >= fence.length && !f[2].trim()) fence = null
      return
    }
    const h = fence === null && line.match(/^(#{1,6}) +(.+?)\s*#*\s*$/)
    if (h) found.push([i, h[1].length, plain(h[2])])
  })
  return found
}

// The text a heading shows: no code marks, emphasis, link targets or tags.
const plain = (md: string) =>
  md
    .replace(/<[^>]+>/g, '')
    .replace(/!?\[([^\]]*)\]\([^)]*\)/g, '$1')
    .replace(/`+/g, '')
    .replace(/(\*\*|__|\*)/g, '')

// The anchors GitHub gives README headings, and VitePress gives page headings.
const githubSlug = (text: string) =>
  text.toLowerCase().replace(/[^\p{L}\p{M}\p{N}\p{Pc} -]/gu, '').replace(/ /g, '-')
const vitepressSlug = (text: string) =>
  text
    .normalize('NFKD')
    .replace(/[\u0300-\u036F]/g, '')
    .replace(/[\u0000-\u001f]/g, '')
    .replace(/[\s~`!@#$%^&*()\-_+=[\]{}|\\;:"'“”‘’<>,.?/]+/g, '-')
    .replace(/-{2,}/g, '-')
    .replace(/^-+|-+$/g, '')
    .replace(/^(\d)/, '_$1')
    .toLowerCase()
function unique(slug: string, seen: Set<string>) {
  let id = slug
  for (let i = 1; seen.has(id); i++) id = `${slug}-${i}`
  seen.add(id)
  return id
}

// Most pages include sections of README.md (between `<!-- #region name -->`
// markers), so the README stays the single source of truth. Its links point
// at README anchors; map each one to the page and heading that show it.
const readmeAnchors = new Map<number, string>()
{
  const seen = new Set<string>()
  for (const [line, , text] of headings(readme)) readmeAnchors.set(line, unique(githubSlug(text), seen))
}
const anchorLinks: Record<string, string> = {}
{
  // processor pages first, so their sections win over pages that repeat them
  const order = (file: string) => ['processors/', 'reference/', 'guide/'].findIndex((p) => file.startsWith(p)) >>> 0
  const files = pages().sort((a, b) => order(a) - order(b) || a.localeCompare(b))
  const inner: [string, string][] = []
  for (const file of files) {
    const path = '/' + file.replace(/(^|\/)index\.md$/, '$1').replace(/\.md$/, '')
    const source = readFileSync(join(docs, file), 'utf8').replace(/^---\n[\s\S]*?\n---\n/, '')
    // the page's lines, with the README line each included line comes from
    const lines: [number | null, string][] = []
    for (const line of source.split('\n')) {
      const name = line.trim().match(/^<!--@include: [./]*README\.md#([\w-]+)-->$/)?.[1]
      if (!name) {
        lines.push([null, line])
        continue
      }
      lines.push(...region(name)!)
      // the heading just above a region is the page itself
      const heading = readmeAnchors.get(region(name)![0][0] - 2)
      if (heading) anchorLinks[heading] ??= path
    }
    const seen = new Set<string>()
    for (const [i, , text] of headings(lines.map(([, l]) => l))) {
      const id = unique(vitepressSlug(text), seen)
      const from = lines[i][0]
      if (from !== null) inner.push([readmeAnchors.get(from)!, `${path}#${id}`])
    }
  }
  for (const [anchor, link] of inner) anchorLinks[anchor] ??= link
}

// Repository files the README links to.
const fileLinks: Record<string, string> = {
  'CONTRIBUTING.md': '/contributing',
  'LICENSE.txt': `${repo}/blob/develop/LICENSE.txt`,
}

function readmeLink(href: string): string | undefined {
  if (href in fileLinks) return fileLinks[href]
  if (!href.startsWith('#')) return undefined
  return anchorLinks[decodeURIComponent(href.slice(1))]
}

// Fail when an included README section links to an anchor no page shows.
{
  const dead = new Set<string>()
  for (const file of pages()) {
    const page = readFileSync(join(docs, file), 'utf8')
    for (const [, name] of page.matchAll(includeRE)) {
      const lines = region(name)!.map(([, l]) => l)
      const code = new Set<number>()
      let fence: string | null = null
      lines.forEach((line, i) => {
        const f = line.match(/^\s*(`{3,}|~{3,})(.*)$/)
        if (f && !(f[1][0] === '`' && f[2].includes('`'))) {
          if (fence === null) fence = f[1]
          else if (f[1][0] === fence[0] && f[1].length >= fence.length && !f[2].trim()) fence = null
          code.add(i)
        } else if (fence !== null || /^( {4}|\t)/.test(line)) code.add(i)
      })
      lines.forEach((line, i) => {
        if (code.has(i)) return
        for (const [, href] of line.replace(/`[^`]*`/g, '').matchAll(/\]\((#[^)\s]+)\)/g))
          if (!readmeLink(href)) dead.add(`${file}: README.md links to ${href}, which no page shows`)
      })
    }
  }
  if (dead.size) throw new Error(`Dead README anchors:\n  ${[...dead].join('\n  ')}`)
}

export default defineConfig({
  lang: 'en-US',
  title: 'Jekyll Spaceship',
  description: 'A minimalistic, powerful and extremely customizable Jekyll plugin.',
  cleanUrls: true,
  lastUpdated: true,
  sitemap: { hostname },

  head: [
    ['link', { rel: 'icon', type: 'image/svg+xml', href: '/favicon.svg' }],
    ['link', { rel: 'apple-touch-icon', href: '/apple-touch-icon.png' }],
    ['meta', { name: 'theme-color', content: '#007fff' }],
    ['meta', { property: 'og:type', content: 'website' }],
    ['meta', { property: 'og:site_name', content: 'Jekyll Spaceship' }],
    ['meta', { property: 'og:image', content: `${hostname}/og-image.png` }],
    ['meta', { property: 'og:image:width', content: '1200' }],
    ['meta', { property: 'og:image:height', content: '630' }],
    ['meta', { property: 'og:image:alt', content: 'Jekyll Spaceship: a minimalistic, powerful and extremely customizable Jekyll plugin' }],
    ['meta', { name: 'twitter:card', content: 'summary_large_image' }],
  ],

  // Per-page link previews and canonical URL (the site-wide og:image and
  // twitter:card are in head above).
  transformHead({ pageData, title, description }) {
    const path = pageData.relativePath.replace(/(^|\/)index\.md$/, '$1').replace(/\.md$/, '')
    const url = `${hostname}/${path}`
    return [
      ['link', { rel: 'canonical', href: url }],
      ['meta', { property: 'og:url', content: url }],
      ['meta', { property: 'og:title', content: title }],
      ['meta', { property: 'og:description', content: description }],
    ]
  },

  markdown: {
    config(md) {
      // README sections start at `####`: move a page's headings up so the
      // highest one below the title is an `h2`, for the outline.
      md.core.ruler.after('block', 'spaceship-heading-levels', (state) => {
        const level = (t: { tag: string }) => Number(t.tag.slice(1))
        const levels = state.tokens.filter((t) => t.type === 'heading_open' && level(t) > 1).map(level)
        const shift = Math.min(...levels) - 2
        if (!(shift > 0)) return
        for (const token of state.tokens)
          if ((token.type === 'heading_open' || token.type === 'heading_close') && level(token) > 1)
            token.tag = `h${level(token) - shift}`
      })
      // GitHub reads the README's `<image>` tags as `<img>`; Vue needs `<img>`.
      md.core.ruler.after('block', 'spaceship-readme-images', (state) => {
        for (const token of state.tokens)
          if (token.type === 'html_block') token.content = token.content.replace(/<image\b/g, '<img')
      })
      md.core.ruler.after('inline', 'spaceship-readme-links', (state) => {
        for (const token of state.tokens) {
          for (const child of token.children ?? []) {
            if (child.type !== 'link_open') continue
            const href = child.attrGet('href')
            const link = href && readmeLink(href)
            if (link) child.attrSet('href', link)
          }
        }
      })
    },
  },

  themeConfig: {
    // for Unreleased.vue
    version,
    logo: { src: '/icon.svg', alt: 'Jekyll Spaceship' },
    siteTitle: 'Jekyll Spaceship',

    nav: [
      { text: 'Guide', link: '/guide/what-is-spaceship', activeMatch: '/guide/' },
      { text: 'Processors', link: '/processors/table', activeMatch: '/processors/' },
      { text: 'Reference', link: '/reference/configuration', activeMatch: '/reference/' },
      { text: 'Contributing', link: '/contributing' },
      {
        text: `v${version}`,
        items: [{ text: 'All releases', link: `${repo}/releases` }],
      },
    ],

    sidebar: [
      {
        text: 'Guide',
        items: [
          { text: 'What is Spaceship?', link: '/guide/what-is-spaceship' },
          { text: 'Installation', link: '/guide/installation' },
          { text: 'Getting Started', link: '/guide/getting-started' },
          { text: 'Configuration', link: '/guide/configuration' },
        ],
      },
      {
        text: 'Writing',
        items: [
          { text: 'Tables', link: '/processors/table' },
          { text: 'MathJax', link: '/processors/mathjax' },
          { text: 'Alerts', link: '/processors/alert' },
          { text: 'Content Tabs', link: '/processors/tabs' },
          { text: 'Code Block Titles', link: '/processors/code' },
          { text: 'Keyboard Keys', link: '/processors/keys' },
          { text: 'Emoji', link: '/processors/emoji' },
          { text: 'Markdown Polyfill', link: '/processors/polyfill' },
          { text: 'Markdown in HTML', link: '/processors/markdown-in-html' },
        ],
      },
      {
        text: 'Diagrams',
        items: [
          { text: 'PlantUML', link: '/processors/plantuml' },
          { text: 'Mermaid', link: '/processors/mermaid' },
          { text: 'Kroki', link: '/processors/kroki' },
        ],
      },
      {
        text: 'Media and Images',
        items: [
          { text: 'Media', link: '/processors/media' },
          { text: 'Image Sizes and Lazy Loading', link: '/processors/image' },
          { text: 'Figure Captions', link: '/processors/figure' },
          { text: 'Artwork', link: '/processors/artwork' },
          { text: 'Maps and 3D Models', link: '/processors/geo' },
        ],
      },
      {
        text: 'Links',
        items: [
          { text: 'Heading Anchors', link: '/processors/anchor' },
          { text: 'GitHub References', link: '/processors/github' },
          { text: 'Wiki Links', link: '/processors/wiki' },
          { text: 'Link Check', link: '/processors/link-check' },
        ],
      },
      {
        text: 'Site',
        items: [
          { text: 'Pagination', link: '/processors/paginate' },
          { text: 'Sitemap', link: '/processors/sitemap' },
          { text: 'Feed', link: '/processors/feed' },
          { text: 'SEO', link: '/processors/seo' },
          { text: 'Search Index', link: '/processors/search' },
          { text: 'Modifying Elements', link: '/processors/element' },
        ],
      },
      {
        text: 'Reference',
        items: [
          { text: 'Configuration', link: '/reference/configuration' },
          { text: 'CSP Hashes', link: '/reference/csp-hashes' },
        ],
      },
    ],

    socialLinks: [{ icon: 'github', link: repo }],

    editLink: {
      // Most pages only show README.md sections: send edits to their source.
      // This function runs in the browser, so it can't use outer variables.
      pattern: ({ filePath }) => {
        const edit = 'https://github.com/jeffreytse/jekyll-spaceship/edit/develop/'
        if (filePath === 'contributing.md') return edit + 'CONTRIBUTING.md'
        if (['index.md', 'guide/getting-started.md', 'reference/csp-hashes.md'].includes(filePath))
          return edit + 'docs/' + filePath
        return edit + 'README.md'
      },
      text: 'Edit this page on GitHub',
    },

    search: { provider: 'local' },
    outline: [2, 3],

    footer: {
      message: `©2019 Project <a href="${repo}">Jekyll Spaceship</a>. Released under the <a href="${repo}/blob/develop/LICENSE.txt">MIT License</a>.`,
      copyright: `Built with ❤︎ by <a href="https://github.com/jeffreytse">jeffreytse</a> and <a href="${repo}/graphs/contributors">contributors</a>`,
    },
  },
})
