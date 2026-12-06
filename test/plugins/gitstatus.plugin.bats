# shellcheck shell=bats

load "${MAIN_BASH_IT_DIR?}/test/test_helper.bash"

function local_setup_file() {
	setup_libs "helpers"
}

# Plugins load before base.theme.bash gives SCM_CHECK its default, so it is unset here.
@test "gitstatus plugin: loads without error when SCM_CHECK is unset" {
	unset SCM_CHECK
	run source "${BASH_IT?}/plugins/available/gitstatus.plugin.bash"
	refute_output --partial "parameter not set"
}
