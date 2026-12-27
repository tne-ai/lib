#!/usr/bin/env bats
# lib-install-tier.bats — install tiers min < default < max (r-cto-dev216-install-tiers)
# Run: bats tests/lib-install-tier.bats

LIB="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)/lib-install.sh"

tier() { bash -c "source '$LIB'; $*"; }

@test "tier defaults to default" {
	run env -u INSTALL_TIER bash -c "source '$LIB'; echo \$INSTALL_TIER"
	[ "$output" = "default" ]
}

@test "rank orders min, default, max" {
	# shellcheck disable=SC2016
	run tier 'echo $(install_tier_rank min) $(install_tier_rank default) $(install_tier_rank max)'
	[ "$output" = "0 1 2" ]
}

@test "set accepts each tier and exports it" {
	for t in min default max; do
		run tier "install_tier_set $t && bash -c 'echo \$INSTALL_TIER'"
		[ "$status" -eq 0 ]
		[ "$output" = "$t" ]
	done
}

@test "set rejects minimal, maximal and junk" {
	for t in minimal maximal full ""; do
		run tier "install_tier_set '$t'"
		[ "$status" -eq 1 ]
		[[ "$output" == *"min, default or max"* ]]
	done
}

@test "at_least is true at or above the tier" {
	run tier 'install_tier_set min; install_tier_at_least min'
	[ "$status" -eq 0 ]
	run tier 'install_tier_set default; install_tier_at_least min && install_tier_at_least default'
	[ "$status" -eq 0 ]
	run tier 'install_tier_set max; install_tier_at_least min && install_tier_at_least default && install_tier_at_least max'
	[ "$status" -eq 0 ]
}

@test "at_least is false below the tier" {
	run tier 'install_tier_set min; install_tier_at_least default'
	[ "$status" -eq 1 ]
	run tier 'install_tier_set default; install_tier_at_least max'
	[ "$status" -eq 1 ]
}

@test "a bad INSTALL_TIER in the environment fails closed" {
	run env INSTALL_TIER=bogus bash -c "source '$LIB'; install_tier_at_least min"
	[ "$status" -eq 1 ]
}
