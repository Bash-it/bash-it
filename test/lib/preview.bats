# shellcheck shell=bats

load "${MAIN_BASH_IT_DIR?}/test/test_helper.bash"

function local_setup_file() {
	setup_libs "preview"
}

@test "preview: each theme name reaches the child shell without leaking to the caller" {
	# stand in for the interactive child: report only what it inherits
	function bash() { command bash -c 'echo "theme=${BASH_IT_THEME-}"'; }
	unset BASH_IT_THEME
	BASH_IT_THEME='mine' # not exported, as in the .bashrc template

	run _bash-it-preview pure bobby
	assert_success
	assert_line "theme=pure"
	assert_line "theme=bobby"

	_bash-it-preview pure > /dev/null
	assert_equal "${BASH_IT_THEME}" 'mine'
}
