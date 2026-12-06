# Marketplace-only GitHub Actions workflows

These workflows only make sense in a plugin marketplace repo (for example
`tne-plugins`). `make install-repo` copies this directory into `.github/workflows`
only when the repo has a `.claude-plugin/` directory, or when you pass
`PLUGIN_INSTALL=yes`. Every other repo gets `../workflow.base/` alone.

| Workflow                          | Needs                          |
| --------------------------------- | ------------------------------ |
| `stamp-marketplace.workflow.yaml` | `scripts/stamp-marketplace.sh` |
| `validate-plugins.workflow.yaml`  | `plugins/tne-ja/**`            |
| `sync-skills.yml`                 | `plugins/*/skills/*/SKILL.md`  |

Do not put generic workflows here. Those belong in `../workflow.base/`.
