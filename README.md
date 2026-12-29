# Rich's Fine Library

## Creating from template

If you are creating a new directory, then you can just:

1. Copy the Makefile.base to your brand new repo.
1. Adjust the .INCLUDE_DIR path to include the location of this .lib
1. The run `make install-repo` to get all the default files in place
1. The ones that you should think about are the envrc.base into your .envrc you
   do not usually want this except at the top level of your project. So if you have
   a ./ws/git/src, then you put it there, but don't put it below because lower
   .envrc mask the upper ones. You just want one place to put all your
   configuration. Particularly if you have keys that are read from 1Password

## CI / GitHub Actions

Private repo workflows use [Blacksmith](https://www.blacksmith.sh) runners
(2× faster, 3,000 free min/month). Public repos automatically use free
GitHub-hosted runners. Activated via the `RUNNER_LABEL` repo variable —
set with `make runner-label` or see
[tne-ai/bin](https://github.com/tne-ai/bin#github-actions-blacksmith-runners)
for full setup docs.

## Install tiers

`lib-install.sh` gives every install script the same three tiers, modelled on
rustup profiles. See `plans/2026-12-26-install-tiers.md` for the reasons.

| Tier      | Meaning                                   |
| --------- | ----------------------------------------- |
| `min`     | the smallest working machine              |
| `default` | what you get with no flag                 |
| `max`     | everything, including heavy optional apps |

A script takes `-T min|default|max`, which sets `INSTALL_TIER`. In the script:

```bash
install_tier_set "$INSTALL_TIER" || exit 1
if install_tier_at_least default; then
    # runs for default and max
fi
```

Tests are in `tests/lib-install-tier.bats`.

## Asking a model from a script

`lib-ai.sh` has `ai_ask PROMPT [MODEL]` and `ai_ask_json PROMPT [MODEL]`. Data to read goes on stdin.
Both use your Claude subscription login, never the pay-as-you-go API: `ai_login` checks
`claude auth status`, runs `claude auth login --claudeai` when you have a terminal, and removes
`ANTHROPIC_API_KEY` and `ANTHROPIC_AUTH_TOKEN` from the call. `AI_ASK_PAYG=true` opts out.
The call runs on haiku (`AI_ASK_MODEL` changes it) with no tools, skills or MCP servers, which costs
about $0.002 a call against $0.31 for a default `claude -p`. The reply is a claim, so check it with a
script before acting on it (r-cto-dev213-code-or-ai).

```bash
source lib-ai.sh
verdict=$(ai_ask_json 'Reply only JSON {"same": true|false}: ...') || exit 1
```

Tests are in `tests/lib-ai-ask.bats`; they use a stub `claude`, so they cost nothing.

## Getting to the full documentation

This has moved to a Mkdocs formatted website at
[lib](https://lib/docs.tongfamily.com) which is actually hosted thanks to
[Netlify](https://netlify.com).

You can also browse the documents by looking through [docs](docs)

You can also get these documentation yourself by cloning this repo and running:

`````sh # start and the make mkdocs open http://locahost:800w # when you are
documentation make mkdocs-stop ``` ````
```
`````
