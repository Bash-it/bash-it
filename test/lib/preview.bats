# shellcheck shell=bats

load "${MAIN_BASH_IT_DIR?}/test/test_helper.bash"

function local_setup_file() {
	setup_libs "preview"
}

function local_setup() {
	BASH_IT="${BATS_TEST_TMPDIR?}"
	mkdir -p "$BASH_IT/themes/bobby" "$BASH_IT/themes/pure"
	touch "$BASH_IT/themes/bobby/bobby.theme.bash" "$BASH_IT/themes/pure/pure.theme.bash"

	# stand in for the interactive child: report only what it inherits
	# shellcheck disable=SC2329
	function bash() { command bash -c 'echo "theme=${BASH_IT_THEME-}"'; }
}

@test "preview: each theme name reaches the child shell without leaking to the caller" {
	unset BASH_IT_THEME
	BASH_IT_THEME='mine' # not exported, as in the .bashrc template

	run _bash-it-preview pure bobby
	assert_success
	assert_line "theme=pure"
	assert_line "theme=bobby"

	_bash-it-preview pure > /dev/null
	assert_equal "${BASH_IT_THEME}" 'mine'
}

@test "preview: bash-it preview shows all themes by default" {
	run bash-it preview
	assert_success
	assert_line -n 1 'theme=bobby'
	assert_line -n 2 'theme=pure'
}

@test "preview: bash-it preview all shows the same themes as the default" {
	run bash-it preview all
	assert_success
	assert_line -n 1 'theme=bobby'
	assert_line -n 2 'theme=pure'
}

@test "preview: complete a theme name from the list of all themes" {
	local COMP_CWORD=2
	local -a COMP_WORDS=(bash-it preview pu)
	# read -d '' returns nonzero at the end of compgen's output.
	_bash-it-preview || true
	assert_equal "${COMPREPLY[*]}" pure
}
