#!/usr/bin/env bats
# install-repo-gitignore.bats — install-repo must leave .worktree/ ignored in
# repos whose .gitignore already exists (rsync never overwrites it without FORCE).
# Per r-cai-arch168 / r-cai-ethos16: worktrees live at <repo>/.worktree/<name>.
#
# Run: bats tests/install-repo-gitignore.bats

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
	run make -f "$LIB_DIR/include.mk" install-repo WS_DIR="$WS"
}

count_entry() {
	grep -cx '.worktree/' "$REPO/.gitignore"
}

@test "repo with no .gitignore gets .worktree/ ignored" {
	run_install
	[ "$status" -eq 0 ]
	[ "$(count_entry)" -eq 1 ]
}

@test "existing .gitignore without the entry gets exactly one" {
	printf 'node_modules/\n' >"$REPO/.gitignore"
	run_install
	[ "$status" -eq 0 ]
	grep -qx 'node_modules/' "$REPO/.gitignore"
	[ "$(count_entry)" -eq 1 ]
}

@test "existing .gitignore missing a trailing newline is not corrupted" {
	printf 'node_modules/' >"$REPO/.gitignore"
	run_install
	[ "$status" -eq 0 ]
	grep -qx 'node_modules/' "$REPO/.gitignore"
	[ "$(count_entry)" -eq 1 ]
}

@test "idempotent: a second run adds nothing" {
	run_install
	[ "$status" -eq 0 ]
	run_install
	[ "$status" -eq 0 ]
	[ "$(count_entry)" -eq 1 ]
}

@test ".worktree/ is actually ignored by git afterwards" {
	run_install
	[ "$status" -eq 0 ]
	mkdir -p "$REPO/.worktree/x"
	touch "$REPO/.worktree/x/f"
	run git -C "$REPO" check-ignore -q .worktree/x/f
	[ "$status" -eq 0 ]
}
