// GitHub stars and RubyGems downloads, fetched once per build (each deploy
// refreshes them). A failed request only hides the number; it never fails
// the build.
export interface Data {
  stars: number | null
  downloads: number | null
}

declare const data: Data
export { data }

async function get<T>(url: string): Promise<T | null> {
  try {
    const res = await fetch(url, { headers: { Accept: 'application/json' }, signal: AbortSignal.timeout(5000) })
    return res.ok ? ((await res.json()) as T) : null
  } catch {
    return null
  }
}

export default {
  async load(): Promise<Data> {
    const [repo, gem] = await Promise.all([
      get<{ stargazers_count?: number }>('https://api.github.com/repos/jeffreytse/jekyll-spaceship'),
      get<{ downloads?: number }>('https://rubygems.org/api/v1/gems/jekyll-spaceship.json'),
    ])
    return { stars: repo?.stargazers_count ?? null, downloads: gem?.downloads ?? null }
  },
}
