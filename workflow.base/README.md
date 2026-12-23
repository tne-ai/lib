# Rich's Fine GitHub Actions default Workflows

The activated ones should end in .yaml or .yml. To disable an action,
just add any other suffix, we use `.yaml.disabled` (or `.yml.disabled`) as a convention.

**Policy: disable, don't delete.** Workflows are trivial to turn off and back on
by renaming, so retire one by adding the `.disabled` suffix and keep the file in
`workflow.base/`. Delete a workflow only when it is broken beyond repair, not
because it is unused today. This keeps it available to every repo that wants it
later and keeps `make install-repo` distributing one consistent set.

This gets copied into your repo with `make install-repo` and you can modify

## Workflow inventory

| Workflow                                                                                       | Default state | Scope                                                                                                                               |
| ---------------------------------------------------------------------------------------------- | ------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| `lint.workflow.yaml`                                                                           | active        | all repos — pre-commit + bats unit suite (on push/PR/tag)                                                                           |
| `claude-review.yml.disabled` / `claude-security.yml.disabled`                                  | **disabled**  | all repos — Claude PR review + security; review runs in-session via `p-cto-dev50-code-review`; enable by renaming to `.yml`         |
| `claude.yml.disabled` / `claude-triage.yml.disabled`                                           | **disabled**  | all repos — @claude mentions and issue triage; enable by renaming to `.yml`                                                         |
| `dependabot.automerge.workflow.yaml`                                                           | active        | all repos                                                                                                                           |
| `stamp-marketplace.workflow.yaml` / `validate-plugins.workflow.yaml` / `sync-skills.yml`       | active        | marketplace repos only — moved to `../workflow.plugin.base/`; installed when the repo has `.claude-plugin/` or `PLUGIN_INSTALL=yes` |
| `homebrew-formula-bump.workflow.yaml.disabled` / `trigger-formula-bump.workflow.yaml.disabled` | **disabled**  | formula/tap repos only — enable by renaming to `.workflow.yaml`                                                                     |
| `youtube-sync.yaml.disabled`                                                                   | **disabled**  | mktg only — enable with `mv youtube-sync.yaml.disabled youtube-sync.yml`                                                            |

Repo-specific workflows ship here as `*.yaml.disabled` so they distribute to every
repo (versioned, discoverable) but stay dormant until a repo renames them to enable.
Active plugin-only jobs are the exception: they live in `workflow.plugin.base/` so a
plain repo never receives them (r-cto-dev110 Law 3 needs a matching update).
