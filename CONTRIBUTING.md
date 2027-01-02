# Contributing to jekyll-spaceship

Thanks for helping! This guide covers how to set up the project, how the
test suite is organized, and the workflow we use for changes.

## Setup

```sh
git clone https://github.com/jeffreytse/jekyll-spaceship.git
cd jekyll-spaceship
bundle install
bundle exec rspec        # or: script/test
```

To test against a specific Jekyll version:

```sh
JEKYLL_VERSION="~> 3.9" bundle update && bundle exec rspec
```

## Test-driven development

Every change starts with a test. We follow red → green → refactor:

1. **Red** – write the smallest spec describing the behaviour you want
   (or the bug you are fixing) and run it. It must fail, and fail on an
   assertion, not because of a typo or load error.
2. **Green** – write the minimum code that makes it pass.
3. **Refactor** – clean up while the whole suite stays green.

Bug fixes always come with a regression spec that fails without the fix.
Ship the spec and the fix in the same commit.

Found a bug you are not fixing right now? Write the spec for the correct
behaviour and mark it `pending 'known bug: <cause>'`. The suite stays
green, and the spec turns red (telling you to remove `pending`) once the
bug is fixed.

### Test layout

| Directory | Layer | What belongs here |
|---|---|---|
| `spec/jekyll-spaceship/cores/` | Unit | `Config`, `Html`, `Manager`, `Processor`, `Type` |
| `spec/jekyll-spaceship/processors/` | Unit | One file per processor, testing its methods directly |
| `spec/behaviour/` | Behaviour | README features as executable examples, run through the full markdown → kramdown → html pipeline |
| `spec/integration/` | Integration | Real `Jekyll::Site` builds: hooks, config, pages/posts/collections |
| `spec/e2e/` | End-to-end | Runs `jekyll build` on `spec/fixtures/site` and compares with golden files in `spec/fixtures/expected` |

Prefer the lowest layer that can prove the behaviour. Most new specs
should be unit or behaviour specs.

When you add or change a documented feature, add or update the matching
example in `spec/behaviour/` so the README and the code cannot drift apart.

### Helpers

Available in every spec (see `spec/support/`):

- `build_processor(Klass, config)` – processor with config merged over its
  defaults, like a `jekyll-spaceship.<processor>` section in `_config.yml`.
- `process_markdown(processor, md)` / `process_html(processor, body)` –
  run one stage of a processor.
- `render_markdown(processor, md)` – markdown stage, kramdown, html stage.
- `stub_http(url, body:, content_type:, status:)` – the suite never touches
  the network; any unstubbed `Net::HTTP.get_response` call raises.

### Useful commands

```sh
bundle exec rspec spec/jekyll-spaceship     # unit specs only (fast)
bundle exec rspec --tag ~e2e                # everything except e2e
bundle exec rspec --only-failures           # re-run what failed last time
bundle exec rspec --seed 1234               # reproduce a random order
UPDATE_SNAPSHOTS=1 bundle exec rspec spec/e2e   # accept new golden files
UPDATE_ARTWORK_SNAPSHOTS=1 bundle exec rspec spec/jekyll-spaceship/cores/artwork_snapshots_spec.rb
                                            # accept new artwork SVGs
```

Specs run in random order. If a spec only fails with a particular seed,
it depends on state left by another spec (often class-level state in
`Manager` or `Config`). Fix the coupling rather than the order.

Golden files are reviewed like code: when you update them, check the diff
and explain the change in your pull request. The artwork snapshots
(`spec/fixtures/artwork/snapshots/`) are the SVG of every built-in style
for a fixed page: convert a changed one to PNG (`rsvg-convert file.svg -o
file.png`) and look at it before accepting it.

### Coverage

Every run measures line and branch coverage with SimpleCov. Open
`coverage/index.html` to see which lines and branches your specs miss.
CI fails when the full suite drops below 95% line or 85% branch coverage.
The `Coverage` job's summary shows the numbers for every pull request.
Partial local runs are not checked, so run `CI=true bundle exec rspec` to
apply the same check locally.

## Branches (git flow)

| Branch | From | Merges into | Use for |
|---|---|---|---|
| `master` | – | – | Released code only; every merge is tagged |
| `develop` | `master` | – | Integration branch for the next release |
| `feature/<name>` | `develop` | `develop` | New features, refactors and non-urgent fixes |
| `release-please--branches--master` | `master` | `master` | The release pull request, opened by release-please (see [Releasing](#releasing)) |
| `hotfix/<x.y.z>` | `master` | `master` and `develop` | Urgent fixes to the released version |

Open pull requests against `develop`, except hotfixes, which target
`master`.

### Merging

- `feature/*` pull requests are **squash merged**, so each one becomes a
  single commit on `develop`. The squash commit subject is the pull request
  title (GitHub appends the number), so write the title as a Conventional
  Commit, e.g. `feat(search): add a search index`.
- `develop` → `master` and `hotfix/*` pull requests use a **merge commit**.
  Squashing them would give `master` commits that `develop` doesn't have, and
  would hide the commits release-please reads. The release pull request is
  squash merged.
- For stacked pull requests, retarget the dependent pull request to
  `develop` before deleting its base branch. Otherwise GitHub closes it.

## Commit messages

We use [Conventional Commits](https://www.conventionalcommits.org):

```
<type>(<optional scope>): <imperative summary, max 72 chars>

<optional body: why the change is needed>
```

Common types: `feat`, `fix`, `perf`, `refactor`, `test`, `docs`, `build`,
`ci`, `chore`. Scopes are usually a processor or core name, e.g.
`fix(emoji): ...`, `feat(media): ...`, `test(table): ...`.

Keep commits focused: one logical change per commit.

Pull requests are squash merged, so their title becomes the commit that
release-please reads for the changelog. A `pr-title` check makes sure it
follows Conventional Commits.

## Releasing

Releases are made by [release-please](https://github.com/googleapis/release-please)
from the Conventional Commits on `master`. Only a maintainer starts one:
nothing opens a release pull request on its own.

1. **Bring `develop` into `master`.** Open a pull request from `develop`
   into `master` and merge it with a merge commit.
2. **Open the release pull request.** Run the workflow by hand: Actions →
   release-please → Run workflow, or `gh workflow run release-please.yml`.
   It opens, or updates, a pull request titled `chore(master): release X.Y.Z`
   with:
   - the next version, worked out from the commits since the last release
     (`feat` bumps the minor version and `fix` the patch, while below 1.0).
     To choose the version instead, fill in the workflow's **version** field,
     e.g. `gh workflow run release-please.yml -f version=1.0.0`;
   - its `CHANGELOG.md` entry;
   - the bump of `VERSION` in `lib/jekyll-spaceship/version.rb`.
3. **Release.** Merge that pull request. The workflow then:
   - creates the `vX.Y.Z` tag and the GitHub release, with the changelog
     as its notes;
   - checks that the tag matches `VERSION`, runs the suite, and publishes
     the gem to RubyGems.org through trusted publishing. No API key is
     stored.
4. **Merge `master` back into `develop`**, so `develop` gets the version
   bump and the changelog.

Don't edit `CHANGELOG.md` or `VERSION` by hand: release-please would
overwrite them.

The release pull request is opened with `GITHUB_TOKEN`, so CI doesn't run on
it. Either add a `RELEASE_PLEASE_TOKEN` secret (a token that can open pull
requests), or re-run the tests by hand before merging.

## Website

The website, [jekyll-spaceship.jeffreytse.net](https://jekyll-spaceship.jeffreytse.net),
is made from the Markdown files in `docs/` by [VitePress](https://vitepress.dev).
It has its own `package.json` in `docs/`, so the gem stays free of npm files.
To see your changes:

```sh
cd docs
npm install
npm run dev
```

Most pages include sections of `README.md`, marked with
`<!-- #region name -->` and `<!-- #endregion name -->` comments, so the
README stays the one place to document a feature. GitHub doesn't show these
comments. Keep them when you edit the README, and add a region when a page
needs a new section; the pages in `docs/processors/` show how to include
one. `npm run build` fails on dead links, on a region a page includes that the
README no longer has, and on a README link to an anchor that no page shows.

The website is deployed from `develop` by the `docs` workflow, so that it
shows what is coming. Mark what the released version doesn't have yet with
the version that will bring it. The mark disappears by itself once
`lib/jekyll-spaceship/version.rb` reaches that version, after the release
is merged back into `develop`. Put the marks in `docs/`, not in the README:

```md
<Unreleased since="0.11.0">

The `format` option. Version 0.10 always renders emoji as images.

</Unreleased>
```

### Setup

These are needed once:

- **Pages**: in the settings of the repository, choose GitHub Actions as
  the source of GitHub Pages, which lets the default branch, `develop`,
  deploy.
- **Domain**: set the custom domain to `jekyll-spaceship.jeffreytse.net`,
  and turn on Enforce HTTPS once the certificate is issued. The domain
  needs a `CNAME` record that points to `jeffreytse.github.io`.

## Pull requests

- CI runs the suite on several Ruby and Jekyll versions; it must be green.
- Describe what changed and why, and how you tested it.
- Update `README.md` and `spec/behaviour/` for user-visible changes.
