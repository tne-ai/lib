#!/usr/bin/env bats
# lib-mac.bats — mac_dmg_install (lib-mac.sh)
# download_url is stubbed (no network); apps install into a temp MAC_APPS_DIR,
# never /Applications. dmg fixtures need hdiutil, so those tests are darwin-only.
# Run: bats tests/lib-mac.bats

bats_require_minimum_version 1.5.0

LIB="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)/lib-mac.sh"

# shellcheck disable=SC2329 # stubs are called by the sourced lib
setup() {
	T="$(mktemp -d)"
	export DOWNLOAD_DIR="$T/cache" MAC_APPS_DIR="$T/apps"
	export GK_LOG="$T/gk.log"
	: >"$GK_LOG"
	mkdir -p "$DOWNLOAD_DIR"
	# shellcheck disable=SC1090
	source "$LIB"
	log_verbose() { :; }
	log_error() { echo "ERROR: $*" >&2; }
	# like lib-install.sh download_url: curl without -f, so a 404 page is cached
	download_url() {
		curl -sSL -o "$2" "$1"
	}
	mac_gatekeeper_allow() { echo "$*" >>"$GK_LOG"; }
}

teardown() {
	rm -rf "$T"
}

# make_dmg: build $T/Foo.dmg containing Foo.app
make_dmg() {
	[[ $OSTYPE =~ darwin ]] || skip "needs hdiutil"
	mkdir -p "$T/src/Foo.app/Contents"
	echo x >"$T/src/Foo.app/Contents/marker"
	hdiutil create -quiet -srcfolder "$T/src" -volname Foo "$T/Foo.dmg"
}

@test "html page instead of a dmg is rejected and uncached" {
	echo "<html>404</html>" >"$T/Foo.dmg"
	run mac_dmg_install Foo "file://$T/Foo.dmg"
	[ "$status" -eq 1 ]
	[ ! -e "$DOWNLOAD_DIR/Foo.dmg" ]
	[ ! -e "$MAC_APPS_DIR/Foo.app" ]
}

@test "installs the app from a dmg into MAC_APPS_DIR" {
	make_dmg
	run mac_dmg_install Foo "file://$T/Foo.dmg"
	[ "$status" -eq 0 ]
	[ -f "$MAC_APPS_DIR/Foo.app/Contents/marker" ]
}

@test "gatekeeper bypass is not run by default" {
	make_dmg
	run mac_dmg_install Foo "file://$T/Foo.dmg"
	[ "$status" -eq 0 ]
	[ ! -s "$GK_LOG" ]
}

@test "gatekeeper bypass runs with -g" {
	make_dmg
	run mac_dmg_install -g Foo "file://$T/Foo.dmg"
	[ "$status" -eq 0 ]
	grep -q "Foo.app" "$GK_LOG"
}

@test "second call is a no-op, FORCE=true reinstalls" {
	make_dmg
	mac_dmg_install Foo "file://$T/Foo.dmg"
	echo keep >"$MAC_APPS_DIR/Foo.app/extra"
	run mac_dmg_install Foo "file://$T/Foo.dmg"
	[ "$status" -eq 0 ]
	[ -f "$MAC_APPS_DIR/Foo.app/extra" ]
	FORCE=true run mac_dmg_install Foo "file://$T/Foo.dmg"
	[ "$status" -eq 0 ]
	[ ! -e "$MAC_APPS_DIR/Foo.app/extra" ]
}

@test "fails clearly when download_url is not sourced" {
	unset -f download_url
	run mac_dmg_install Foo "file://$T/Foo.dmg"
	[ "$status" -eq 1 ]
	[[ $output == *"download_url"* ]]
}
