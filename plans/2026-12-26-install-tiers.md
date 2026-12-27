# ADR: Install tiers min, default and max

- Status: accepted
- Date: 2026-12-26
- Rule: `r-cto-dev216-install-tiers`

## Context

`user-install.sh` had two booleans, `-m` for minimal and `-e` for extra. The
scripts in `bin` had no shared meaning for "small" or "everything": `-m`
meant minimal in `user-install.sh`, macOS system updates in `install.sh`, and
install ollama in `install-ollama-model.sh`. Heavy optional apps, such as
VLC, IINA and kodi, had no agreed home.

## Standard we looked at

No formal standard exists for install-tier flags. The closest precedent is the
[rustup profiles](https://rust-lang.github.io/rustup/concepts/profiles.html):
`minimal`, `default` and `complete`, chosen by one option
(`rustup install --profile <name>`). [Istio](https://istio.io/v1.7/docs/setup/additional-setup/config-profiles)
and Oracle InForm use the same named-profile idea.
[clig.dev](https://clig.dev/) and the
[.NET guidance](https://learn.microsoft.com/en-us/dotNET/standard/commandline/design-guidance)
say to keep short aliases few, which favours one tier flag over several
booleans.

## Decision

1. Three nested tiers: `min` < `default` < `max`. Each tier contains the one
   below it.
2. One flag, `-T <tier>`, backed by the `INSTALL_TIER` environment variable.
   The default is `default`.
3. Shared helpers in `lib-install.sh`: `install_tier_rank`, `install_tier_set`
   and `install_tier_at_least`. A bad value is an error, and a bad
   `INSTALL_TIER` makes `install_tier_at_least` fail closed.
4. No aliases. `-m`, `-e`, `MINIMAL` and `EXTRA` are removed from
   `user-install.sh`.
5. We use `min` and `max`, not rustup's `minimal` and `complete`, so the
   names match in length and `max` does not suggest that everything installs.

## Tier contents in `user-install.sh`

| Tier    | Adds                                                    |
| ------- | ------------------------------------------------------- |
| min     | the always-installed list: shell, editors, core tools   |
| default | office, chat, IINA and the other heavier casks          |
| max     | VLC, kodi, snaps, extra packages and Mac App Store apps |

Octave and Acrobat Reader are no longer installed in any tier.

## Consequences

- VLC moved out of the always-installed list, so the default install and
  Linux installs no longer get it. This was confirmed by the owner.
- rustup's `complete` profile "will almost always fail" because components
  disappear. The `max` tier carries the same risk, so its package lists need
  a check that every name still resolves.
- `install.sh` and `user-install.sh` have adopted the same helpers and the
  same `-T` flag.
