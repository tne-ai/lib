# Architecture

## Install tiers

`lib-install.sh` holds the install tier model. Tiers are ordered:

```text
min (0) < default (1) < max (2)
```

- `INSTALL_TIER` is the one piece of state. It defaults to `default`.
- `install_tier_rank TIER` prints the number above, or returns 1.
- `install_tier_set TIER` validates, then sets and exports `INSTALL_TIER`.
- `install_tier_at_least TIER` is true when the current tier is that tier or
  larger. It fails closed on a bad `INSTALL_TIER`.

A script maps a package block to the lowest tier that should install it with
`if install_tier_at_least <tier>; then`. The scripts parse `-T` themselves
and call `install_tier_set`, so the flag looks the same everywhere.

Why: [plans/2026-12-26-install-tiers.md](plans/2026-12-26-install-tiers.md).
