# shellcheck shell=bats

load "${MAIN_BASH_IT_DIR?}/test/test_helper.bash"

function local_setup_file() {
	setup_libs "helpers"
	load "${BASH_IT?}/lib/completion.bash"
}

function local_setup() {
	MOCK_BIN="${BATS_TEST_TMPDIR}/mock-bin"
	mkdir -p "${MOCK_BIN}"
}

function local_teardown() {
	complete -r terraform tofu 2> /dev/null || true
}

function _mock_binaries() {
	local name
	for name in "$@"; do
		printf '%s\n' '#!/bin/sh' > "${MOCK_BIN}/${name}"
		chmod +x "${MOCK_BIN}/${name}"
	done
}

# Only the mocks are in PATH, so a real terraform or tofu does not matter.
function _load_completion() {
	PATH="${MOCK_BIN}" source "${BASH_IT?}/completion/available/terraform.completion.bash"
}

@test "completion terraform: fails to load when neither terraform nor tofu is in PATH" {
	run _load_completion
	assert_failure
}

# Bash 3.2 prints the command of 'complete -C' without quotes.
@test "completion terraform: registers terraform" {
	_mock_binaries terraform
	_load_completion
	run complete -p terraform
	assert_success
	assert_output --regexp "^complete -C '?terraform'? terraform\$"
	run complete -p tofu
	assert_failure
}

@test "completion terraform: registers tofu" {
	_mock_binaries tofu
	_load_completion
	run complete -p tofu
	assert_success
	assert_output --regexp "^complete -C '?tofu'? tofu\$"
	run complete -p terraform
	assert_failure
}

@test "completion terraform: registers both terraform and tofu" {
	_mock_binaries terraform tofu
	_load_completion
	run complete -p terraform tofu
	assert_success
	assert_line --regexp "^complete -C '?terraform'? terraform\$"
	assert_line --regexp "^complete -C '?tofu'? tofu\$"
}

@test "completion terraform: keeps a completion that is already managed externally" {
	_mock_binaries terraform tofu
	complete -F : terraform
	_load_completion
	run complete -p terraform tofu
	assert_success
	assert_line "complete -F : terraform"
	assert_line --regexp "^complete -C '?tofu'? tofu\$"
}
