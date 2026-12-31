# shellcheck shell=bats
# shellcheck disable=SC2030,SC2031 # intended behavior for BATS

load "${MAIN_BASH_IT_DIR?}/test/test_helper.bash"

function local_setup_file() {
	setup_libs "helpers"
}

function local_setup() {
	type -P ssh-agent > /dev/null || skip "ssh-agent is not installed"

	unset SSH_AUTH_SOCK SSH_AGENT_PID
	export SSH_AGENT_ENV="${BATS_TEST_TMPDIR?}/agent_env"
	# a short path, because the length of a socket path is limited
	SOCKET_DIR="$(mktemp -d /tmp/bash-it.XXXXXX)"
	STARTED_AGENTS="${BATS_TEST_TMPDIR?}/started"
	: > "${STARTED_AGENTS}"
}

function local_teardown() {
	local pid
	[[ -n "${SOCKET_DIR:-}" ]] || return 0
	while read -r pid; do
		kill -9 "${pid}" 2> /dev/null || true
	done < "${STARTED_AGENTS}"
	rm -rf "${SOCKET_DIR}"
}

# Start a real agent, and write down its PID
function ssh-agent() {
	local output
	output="$(command ssh-agent -s -a "${SOCKET_DIR}/${RANDOM}${RANDOM}")" || return
	echo "${output}"
	echo "${output}" | sed -n 's/^SSH_AGENT_PID=\([0-9]*\);.*/\1/p' >> "${STARTED_AGENTS}"
}

# Load the plugin like a new shell does, then run a command
function in_new_shell() {
	(
		source "${BASH_IT?}/plugins/available/sshagent.plugin.bash"
		"$@"
	)
}

# Wait until the state of a process starts with one of the given letters; "" means no process
function wait_for_state() {
	local pid="${1}" state expected _try
	shift
	for _try in {1..50}; do
		state="$(ps -o state= -p "${pid}" || true)"
		for expected in "$@"; do
			[[ "${state:0:1}" != "${expected}" ]] || return 0
		done
		sleep 0.1
	done
	echo "process ${pid} is in state '${state}'" >&2
	return 1
}

function started_agents() {
	grep -c . "${STARTED_AGENTS}"
}

@test "plugins sshagent: a new shell reuses the running agent" {
	local first
	first="$(in_new_shell printenv SSH_AGENT_PID)"

	run in_new_shell printenv SSH_AGENT_PID
	assert_success
	assert_output "${first}"

	run started_agents
	assert_output "1"
}

@test "plugins sshagent: a new shell replaces an agent that is gone" {
	local first
	first="$(in_new_shell printenv SSH_AGENT_PID)"
	kill -9 "${first}"
	wait_for_state "${first}" "" Z

	run in_new_shell printenv SSH_AGENT_PID
	assert_success
	refute_output "${first}"

	run started_agents
	assert_output "2"
}

@test "plugins sshagent: a new shell replaces a stopped agent" {
	local first
	first="$(in_new_shell printenv SSH_AGENT_PID)"
	kill -STOP "${first}"
	wait_for_state "${first}" T

	run in_new_shell printenv SSH_AGENT_PID
	assert_success
	refute_output "${first}"
}

@test "plugins sshagent: a new shell does not trust the PID of another program" {
	echo "echo Agent pid $$;" > "${SSH_AGENT_ENV}"

	run in_new_shell printenv SSH_AGENT_PID
	assert_success
	refute_output "$$"

	run started_agents
	assert_output "1"
}

@test "plugins sshagent: off stops the running agent" {
	local first
	first="$(in_new_shell printenv SSH_AGENT_PID)"

	run in_new_shell sshagent off
	assert_success
	assert_output "Killing ssh-agent (pid:${first}) ... DONE"
	assert_file_not_exist "${SSH_AGENT_ENV}"
}

function stop_agent_and_turn_off() {
	kill -STOP "${SSH_AGENT_PID}"
	wait_for_state "${SSH_AGENT_PID}" T || return
	sshagent off
}

@test "plugins sshagent: off kills a stopped agent" {
	run in_new_shell stop_agent_and_turn_off
	assert_success
	assert_output --partial " ... DONE"
	assert_file_not_exist "${SSH_AGENT_ENV}"
}
