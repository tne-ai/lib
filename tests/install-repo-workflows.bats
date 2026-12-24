#!/usr/bin/env bats
# install-repo-workflows.bats — plugin-only workflows (stamp-marketplace,
# validate-plugins, sync-skills) must install only into marketplace repos.
# Generic workflows (lint, dependabot.automerge) install everywhere; claude*.yml.disabled ship disabled.
#
# Run: bats tests/install-repo-workflows.bats

PLUGIN_ONLY="stamp-marketplace.workflow.yaml validate-plugins.workflow.yaml sync-skills.yml"
GENERIC="lint.workflow.yaml dependabot.automerge.workflow.yaml"
DISABLED="claude.yml.disabled claude-review.yml.disabled claude-security.yml.disabled claude-triage.yml.disabled"

setup() {
	LIB_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
	WS="$(mktemp -d)"
	mkdir -p "$WS/git/src"
	ln -s "$LIB_DIR" "$WS/git/src/lib"
	REPO="$(mktemp -d)"
	cd "$REPO" || return 1
	git init -q
}

teardown() {
	rm -rf "$WS" "$REPO"
}

run_install() {
	run make -f "$LIB_DIR/include.mk" install-repo WS_DIR="$WS" "$@"
}

@test "plain repo gets generic workflows" {
	run_install
	[ "$status" -eq 0 ]
	for f in $GENERIC; do [ -f "$REPO/.github/workflows/$f" ]; done
}

@test "claude workflows ship disabled, not active" {
	run_install
	[ "$status" -eq 0 ]
	for f in $DISABLED; do [ -f "$REPO/.github/workflows/$f" ]; done
	for f in claude.yml claude-review.yml claude-security.yml claude-triage.yml; do [ ! -e "$REPO/.github/workflows/$f" ]; done
}

@test "plain repo gets NO plugin-only workflows" {
	run_install
	[ "$status" -eq 0 ]
	for f in $PLUGIN_ONLY; do [ ! -e "$REPO/.github/workflows/$f" ]; done
}

@test "repo with .claude-plugin/ gets plugin-only workflows too" {
	mkdir -p "$REPO/.claude-plugin"
	run_install
	[ "$status" -eq 0 ]
	for f in $PLUGIN_ONLY $GENERIC; do [ -f "$REPO/.github/workflows/$f" ]; done
}

@test "PLUGIN_INSTALL=yes forces plugin-only workflows" {
	run_install PLUGIN_INSTALL=yes
	[ "$status" -eq 0 ]
	for f in $PLUGIN_ONLY; do [ -f "$REPO/.github/workflows/$f" ]; done
}

@test "a plugins/ dir alone does not make a marketplace" {
	mkdir -p "$REPO/plugins/x"
	run_install
	[ "$status" -eq 0 ]
	for f in $PLUGIN_ONLY; do [ ! -e "$REPO/.github/workflows/$f" ]; done
}
