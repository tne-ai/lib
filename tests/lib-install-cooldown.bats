#!/usr/bin/env bats
# lib-install-cooldown.bats — r-ciso94 cooldown inside brew_install (lib-install.sh)
# brew, gh and curl are stubbed on PATH: no network, no real install.
# Run: bats tests/lib-install-cooldown.bats

bats_require_minimum_version 1.5.0

LIB="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)/lib-install.sh"

setup() {
	STUB="$(mktemp -d)"
	export STUB_LOG="$STUB/calls"
	: >"$STUB_LOG"
	# brew: info (plain and json), list (never installed), install (logged)
	cat >"$STUB/brew" <<'S'
#!/usr/bin/env bash
case "$1" in
info)
	if [[ "$*" == *--json=v2* ]]; then
		echo '{"formulae":[{"tap":"homebrew/core","ruby_source_path":"Formula/f/foo.rb"}]}'
	fi
	exit 0 ;;
list) exit 1 ;;
outdated) echo '{"formulae":[{"name":"foo"}],"casks":[{"name":"bar"}]}'; exit 0 ;;
upgrade) echo "$*" >>"$STUB_LOG"; exit 0 ;;
install) echo "install $*" >>"$STUB_LOG"; exit 0 ;;
esac
S
	# gh: commit date is STUB_AGE_DAYS days ago; STUB_GH_FAIL=1 simulates no network
	cat >"$STUB/gh" <<'S'
#!/usr/bin/env bash
[[ -z "${STUB_GH_FAIL:-}" ]] || exit 1
date -u -d "${STUB_AGE_DAYS:-30} days ago" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null ||
	date -u -v-"${STUB_AGE_DAYS:-30}"d +%Y-%m-%dT%H:%M:%SZ
S
	chmod +x "$STUB/brew" "$STUB/gh"
	export PATH="$STUB:$PATH"
	unset BREW_COOLDOWN_DAYS
}

teardown() { rm -rf "$STUB"; }

run_install() { run bash -c "source '$LIB'; brew_install foo"; }

# bats test_tags=unit
@test "installs a package older than the cooldown" {
	STUB_AGE_DAYS=30 run_install
	[ "$status" -eq 0 ]
	grep -q 'install foo' "$STUB_LOG"
}

# bats test_tags=unit
@test "a package younger than 7 days warns but still installs" {
	STUB_AGE_DAYS=2 run_install
	[ "$status" -eq 0 ]
	[[ "$output" == *"WARNING foo changed 2 day(s) ago"* ]]
	grep -q 'install foo' "$STUB_LOG"
}

# bats test_tags=unit
@test "BREW_COOLDOWN_STRICT=1 refuses a young package and does not install it" {
	BREW_COOLDOWN_STRICT=1 STUB_AGE_DAYS=2 run_install
	[ "$status" -eq 1 ]
	[[ "$output" == *"under the 7-day cooldown"* ]]
	run grep -q 'install foo' "$STUB_LOG"
	[ "$status" -ne 0 ]
}

# bats test_tags=unit
@test "exactly 7 days old is allowed" {
	STUB_AGE_DAYS=7 run_install
	[ "$status" -eq 0 ]
}

# bats test_tags=unit
@test "BREW_COOLDOWN_DAYS=0 disables the check" {
	BREW_COOLDOWN_DAYS=0 STUB_AGE_DAYS=0 run_install
	[ "$status" -eq 0 ]
	grep -q 'install foo' "$STUB_LOG"
}

# bats test_tags=unit
@test "BREW_COOLDOWN_DAYS raises the bar" {
	BREW_COOLDOWN_STRICT=1 BREW_COOLDOWN_DAYS=30 STUB_AGE_DAYS=10 run_install
	[ "$status" -eq 1 ]
}

# bats test_tags=unit
@test "a non-numeric BREW_COOLDOWN_DAYS falls back to 7" {
	BREW_COOLDOWN_STRICT=1 BREW_COOLDOWN_DAYS=abc STUB_AGE_DAYS=2 run_install
	[ "$status" -eq 1 ]
}

# bats test_tags=unit
@test "unknown age installs but says so on stderr" {
	STUB_GH_FAIL=1 run_install
	[ "$status" -eq 0 ]
	[[ "$output" == *"cannot determine the age of foo"* ]]
	grep -q 'install foo' "$STUB_LOG"
}

run_cask() { run bash -c "source '$LIB'; cask_install foo"; }
run_upgrade() { run bash -c "source '$LIB'; brew_upgrade_all"; }

# bats test_tags=unit
@test "cask: a young cask warns and installs" {
	STUB_AGE_DAYS=2 run_cask
	[ "$status" -eq 0 ]
	[[ "$output" == *"WARNING foo changed 2 day(s) ago"* ]]
	grep -q 'install --cask foo' "$STUB_LOG"
}

# bats test_tags=unit
@test "cask: STRICT refuses a young cask" {
	BREW_COOLDOWN_STRICT=1 STUB_AGE_DAYS=2 run_cask
	[ "$status" -eq 1 ]
	run grep -q 'install --cask foo' "$STUB_LOG"
	[ "$status" -ne 0 ]
}

# bats test_tags=unit
@test "upgrade: old packages upgrade silently, formula and cask" {
	STUB_AGE_DAYS=30 run_upgrade
	[ "$status" -eq 0 ]
	[[ "$output" != *WARNING* ]]
	grep -q '^upgrade foo$' "$STUB_LOG"
	grep -q '^upgrade --cask bar$' "$STUB_LOG"
}

# bats test_tags=unit
@test "upgrade: young packages warn and still upgrade" {
	STUB_AGE_DAYS=2 run_upgrade
	[ "$status" -eq 0 ]
	[[ "$output" == *"WARNING foo changed 2 day(s) ago"* ]]
	grep -q '^upgrade foo$' "$STUB_LOG"
}

# bats test_tags=unit
@test "upgrade: STRICT skips young packages and keeps the installed version" {
	BREW_COOLDOWN_STRICT=1 STUB_AGE_DAYS=2 run_upgrade
	[ "$status" -eq 0 ]
	run grep -q '^upgrade' "$STUB_LOG"
	[ "$status" -ne 0 ]
}
