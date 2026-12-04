# Installation

This library is used by the parallel richtong/bin repo and you should put them
next to each other. Normally you want to fork the repo

```shell
cd ~/ws/git
gh fork git@github.com:richtong/lib
gh fork git@github.com:richtong/bin
cd src
git submodule add git@github.com/_yourrepo_/lib
git submodule add git@gihtub.com/_yourrepo_/bin
git submodule update --init lib bin
cd lib
git remote add upstream git@github.com/richtong/lib
cd ../bin
git remote add upstream git@github.com/richtong/bin
```

Then when you make a change or and want to merge from upstream
then you just need to

```shell
cd ~/ws/git/_yourrepo_/bin
git pull --rebase upstream master
# deal with any conflict
git push
```

## Brew install cooldown (r-ciso94)

Net result, by situation (default settings):

| Situation                                                       | What happens                                                         |
| --------------------------------------------------------------- | -------------------------------------------------------------------- |
| First install via `brew_install`, recipe 7+ days old            | Installs, silently.                                                  |
| First install via `brew_install`, recipe under 7 days           | Prints a WARNING on stderr and installs anyway.                      |
| Same, with `BREW_COOLDOWN_STRICT=1`                             | Refuses that package and counts it as a failure; the rest still run. |
| Age cannot be found (offline, rate limit, other tap)            | Prints a warning and installs.                                       |
| Package already installed                                       | `brew_install` skips it. No check.                                   |
| Upgrades (`package_update` runs `brew update` + `brew upgrade`) | **Not checked.** Brew upgrades to whatever is newest.                |
| Casks (`cask_install` runs `brew install --cask`)               | **Not checked** (only formulae go through `brew_install`).           |

The default never blocks, so a fresh machine can always get its tools: Homebrew
keeps only the newest recipe, so there is no older version to fall back to.
The cooldown is a visible nudge, not a gate. Set `BREW_COOLDOWN_STRICT=1` for a
gate on first installs of formulae. Homebrew has no min-age setting of its own,
so the check asks GitHub instead.

### How the date check works

1. `brew info --json=v2 <pkg>` says which tap the package lives in
   (`homebrew/core` or `homebrew/cask`) and the path of its recipe file, for
   example `Formula/c/cliproxyapi.rb`.
2. Every recipe is a file in a public Git repo, so GitHub knows when it last
   changed. We ask for the newest commit on that one file
   (`gh api repos/Homebrew/homebrew-core/commits?path=<file>&per_page=1`,
   or `curl` when `gh` is missing).
3. Today minus that commit's date is the age in whole days. Under the limit,
   a warning is printed and the install goes ahead, because brew has no older
   version to fall back to and a fresh machine must still get its tools. With
   `BREW_COOLDOWN_STRICT=1` the install is refused and counted as a failure;
   the rest of the list still installs.

Think of it as checking the "wet paint" sign: a recipe touched yesterday is
fresh paint, so we wait a week for other people to find any problem first.

### Settings and limits

| Setting                | Meaning                                                                                  |
| ---------------------- | ---------------------------------------------------------------------------------------- |
| `BREW_COOLDOWN_DAYS`   | Minimum age in days. Default 7. `0` turns the check off. A non-number falls back to 7.   |
| `BREW_COOLDOWN_STRICT` | Default off (warn and install). `1`/`true`/`yes`/`on` refuses a package under the limit. |

- A bottle rebuild also changes the recipe file, so it restarts the clock.
  This errs toward warning more often, never less.
- Only first installs of formulae are checked. Upgrades and casks are not (see the table above).
- Needs `jq` plus `gh` or `curl`, and network access. If the age cannot be
  found (offline, rate limited, third-party tap) the install goes ahead and a
  warning is printed on stderr. It never skips the check silently.
- Only `brew_install` enforces this. Scripts that call `brew install`
  directly, including ones that cannot source this library, are not covered.
- Tests: `bats tests/lib-install-cooldown.bats` (brew and gh are stubbed, no
  network).
