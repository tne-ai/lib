#!/usr/bin/env bats
# install-repo-tool-versions.bats — every repo gets .tool-versions from
# tool-versions.base (r-cto-dev195), not only python repos; an existing newer
# file is never overwritten.
#
# Run: bats tests/install-repo-tool-versions.bats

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

@test "plain repo gets .tool-versions pinned to python 3.13" {
	run_install
	[ "$status" -eq 0 ]
	[ -f "$REPO/.tool-versions" ]
	grep -qx 'python 3.13' "$REPO/.tool-versions"
}

@test "existing newer .tool-versions is left alone" {
	echo 'python 3.12' >"$REPO/.tool-versions"
	run_install
	[ "$status" -eq 0 ]
	grep -qx 'python 3.12' "$REPO/.tool-versions"
}

@test "PYTHON_INSTALL=yes still installs .tool-versions once" {
	run_install PYTHON_INSTALL=yes
	[ "$status" -eq 0 ]
	[ -f "$REPO/.tool-versions" ]
	[ -f "$REPO/.envrc" ]
}

@test "default .tool-versions is python only" {
	[ "$(wc -l <"$LIB_DIR/tool-versions.base" | tr -d ' ')" = 1 ]
}

@test "full variant has node 24 and the same python pin" {
	grep -qx 'nodejs 24' "$LIB_DIR/tool-versions.full.base"
	[ "$(awk '$1=="python"{print $2}' "$LIB_DIR/tool-versions.full.base")" = "$(awk '$1=="python"{print $2}' "$LIB_DIR/tool-versions.base")" ]
}
