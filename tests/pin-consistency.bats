#!/usr/bin/env bats
# pin-consistency.bats — one python version, one source (.tool-versions, r-cto-dev195).
# pre-commit cannot read .tool-versions, so its literal pin must match.

setup() {
	LIB_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
	PIN="$(awk '$1=="python"{print $2}' "$LIB_DIR/.tool-versions")"
}

@test ".tool-versions pins python" {
	[ -n "$PIN" ]
}

@test "pre-commit default_language_version matches .tool-versions" {
	run grep -E '^\s*python:\s*python'"$PIN"'\s*$' "$LIB_DIR/.pre-commit-config.yaml"
	[ "$status" -eq 0 ]
}

@test "tool-versions.base python matches .tool-versions" {
	[ "$(awk '$1=="python"{print $2}' "$LIB_DIR/tool-versions.base")" = "$PIN" ]
}

@test "lint workflows read the version file, not a literal" {
	for f in .github/workflows/lint.workflow.yaml workflow.base/lint.workflow.yaml; do
		grep -q 'python-version-file: .tool-versions' "$LIB_DIR/$f"
		! grep -qE '^\s*python-version:' "$LIB_DIR/$f"
	done
}
