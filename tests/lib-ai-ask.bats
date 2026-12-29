#!/usr/bin/env bats
# lib-ai-ask.bats — ai_ask and ai_ask_json, with a stub claude (no network, no cost)
# Run: bats tests/lib-ai-ask.bats

bats_require_minimum_version 1.5.0
LIB="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)/lib-ai.sh"

setup() {
	command -v jq >/dev/null || skip "jq needed"
	T="$(mktemp -d)"
	mkdir -p "$T/bin"
	# the stub answers `auth status` with $STUB_AUTH; otherwise it records its arguments and the
	# API key it saw, and prints $STUB_REPLY, a claude -p --output-format json reply
	cat >"$T/bin/claude" <<'STUB'
#!/usr/bin/env bash
if [[ "$1" == auth ]]; then
	[[ "$2" == login ]] && echo "$*" >"$STUB_LOGIN"
	printf '%s\n' "$STUB_AUTH"
	exit 0
fi
printf '%s\n' "$@" >"$STUB_ARGS"
echo "key=${ANTHROPIC_API_KEY:-none} token=${ANTHROPIC_AUTH_TOKEN:-none}" >"$STUB_ENV"
[[ -n "${STUB_FAIL:-}" ]] && exit 1
printf '%s\n' "$STUB_REPLY"
STUB
	chmod +x "$T/bin/claude"
	export STUB_ARGS="$T/args" STUB_ENV="$T/env" STUB_LOGIN="$T/login"
	export STUB_AUTH='{"loggedIn":true,"authMethod":"claude.ai"}'
	export PATH="$T/bin:$PATH"
}

teardown() { rm -rf "$T"; }

# stub_reply JSON: what the stub claude prints (a function, so the tests do not assign in a bats subshell)
stub_reply() { export STUB_REPLY="$1"; }
stub_auth() { export STUB_AUTH="$1"; }

ask() { bash -c "source '$LIB'; $*"; }

@test "ai_ask prints the result field" {
	stub_reply '{"is_error":false,"result":"ok"}'
	run ask "ai_ask 'say ok'"
	[ "$status" -eq 0 ]
	[ "$output" = "ok" ]
}

@test "ai_ask runs claude with no tools, skills, MCP or saved session, on haiku" {
	stub_reply '{"is_error":false,"result":"ok"}'
	run ask "ai_ask 'say ok'"
	[ "$status" -eq 0 ]
	args="$(tr '\n' ' ' <"$STUB_ARGS")"
	[[ "$args" == *"--tools  "* ]]
	[[ "$args" == *"--disable-slash-commands"* ]]
	[[ "$args" == *"--strict-mcp-config"* ]]
	[[ "$args" == *"--no-session-persistence"* ]]
	[[ "$args" == *"--model haiku"* ]]
	[[ "$args" != *"--bare"* ]]
}

@test "ai_ask takes the model from the argument, then AI_ASK_MODEL" {
	stub_reply '{"is_error":false,"result":"ok"}'
	run env AI_ASK_MODEL=sonnet bash -c "source '$LIB'; ai_ask 'x'"
	[[ "$(tr '\n' ' ' <"$STUB_ARGS")" == *"--model sonnet"* ]]
	run ask "ai_ask 'x' opus"
	[[ "$(tr '\n' ' ' <"$STUB_ARGS")" == *"--model opus"* ]]
}

@test "ai_ask fails on an error reply and on a failed claude" {
	stub_reply '{"is_error":true,"result":"Not logged in"}'
	run ask "ai_ask 'x'"
	[ "$status" -eq 1 ]
	[[ "$output" == *"Not logged in"* ]]
	run env STUB_FAIL=1 bash -c "source '$LIB'; ai_ask 'x'"
	[ "$status" -eq 1 ]
}

@test "ai_ask removes the API key and token from the call, so the subscription is used" {
	stub_reply '{"is_error":false,"result":"ok"}'
	run env ANTHROPIC_API_KEY=sk-test ANTHROPIC_AUTH_TOKEN=tok bash -c "source '$LIB'; ai_ask 'x'"
	[ "$status" -eq 0 ]
	[ "$(cat "$STUB_ENV")" = "key=none token=none" ]
}

@test "AI_ASK_PAYG=true keeps the API key" {
	stub_reply '{"is_error":false,"result":"ok"}'
	stub_auth '{"loggedIn":true,"authMethod":"console"}'
	run env AI_ASK_PAYG=true ANTHROPIC_API_KEY=sk-test bash -c "source '$LIB'; ai_ask 'x'"
	[ "$status" -eq 0 ]
	[ "$(cat "$STUB_ENV")" = "key=sk-test token=none" ]
}

@test "a Console (API billing) login is refused by default" {
	stub_reply '{"is_error":false,"result":"ok"}'
	stub_auth '{"loggedIn":true,"authMethod":"console"}'
	run ask "ai_ask 'x'"
	[ "$status" -eq 1 ]
	[[ "$output" == *"claude auth login --claudeai"* ]]
	[ ! -e "$STUB_ARGS" ]
}

@test "logged out with no terminal fails and says how to log in, without calling the model" {
	stub_reply '{"is_error":false,"result":"ok"}'
	stub_auth '{"loggedIn":false}'
	run ask "ai_ask 'x'"
	[ "$status" -eq 1 ]
	[[ "$output" == *"claude auth login --claudeai"* ]]
	[ ! -e "$STUB_ARGS" ]
}

@test "ai_ask requires a prompt" {
	run -127 ask "ai_ask"
}

@test "ai_ask_json strips a markdown fence and prints compact JSON" {
	# shellcheck disable=SC2016
	stub_reply '{"is_error":false,"result":"```json\n{\"a\": [1, 2]}\n```"}'
	run ask "ai_ask_json 'x'"
	[ "$status" -eq 0 ]
	[ "$output" = '{"a":[1,2]}' ]
}

@test "ai_ask_json rejects a reply that is not JSON" {
	stub_reply '{"is_error":false,"result":"Sure! Here you go."}'
	run ask "ai_ask_json 'x'"
	[ "$status" -eq 1 ]
	[[ "$output" == *"not JSON"* ]]
}
