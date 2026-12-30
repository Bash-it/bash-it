# shellcheck shell=bats

load "${MAIN_BASH_IT_DIR?}/test/test_helper.bash"

function local_setup_file() {
	setup_libs "helpers"
	# Load something, anything...
	load ../../completion/available/capistrano.completion
}

@test "alias-completion: See that aliases with double quotes and brackets do not break the plugin" {
	alias gtest="git log --graph --pretty=format:'%C(bold)%h%Creset%C(magenta)%d%Creset %s %C(yellow)<%an> %C(cyan)(%cr)%Creset' --abbrev-commit --date=relative"
	run load "${BASH_IT?}/completion/available/aliases.completion.bash"

	assert_success
}

@test "alias-completion: See that aliases with single quotes and brackets do not break the plugin" {
	alias gtest='git log --graph --pretty=format:"%C(bold)%h%Creset%C(magenta)%d%Creset %s %C(yellow)<%an> %C(cyan)(%cr)%Creset" --abbrev-commit --date=relative'
	run load "${BASH_IT?}/completion/available/aliases.completion.bash"

	assert_success
}

@test "alias-completion: See that having aliased rm command does not output unnecessary output" {
	alias rm='rm -v'
	run load "${BASH_IT?}/completion/available/aliases.completion.bash"

	assert_output ""
}

@test "alias-completion: wrapper passes the last alias word as the preceding word" {
	function _alias_test_complete() {
		printf '%s\n' "cmd=$1" "cur=$2" "prev=$3" "line=$COMP_LINE" "words=${COMP_WORDS[*]}" "cword=$COMP_CWORD"
	}
	function atest_cmd() { :; }
	complete -F _alias_test_complete atest_cmd
	alias atest="atest_cmd config use-context"
	# The init callback ends a 'read -d ""' at EOF (status 1); bash 3.2 propagates
	# that through bats' errexit, so load without it and check the result below.
	set +e
	load "${BASH_IT?}/completion/available/aliases.completion.bash"
	set -e
	declare -F _alias_completion::atest

	COMP_LINE="atest mi"
	COMP_POINT=${#COMP_LINE}
	# shellcheck disable=SC2030 # each test sets its own COMP_WORDS
	COMP_WORDS=(atest mi)
	COMP_CWORD=1
	run _alias_completion::atest atest mi atest

	assert_success
	assert_line "cmd=atest_cmd"
	assert_line "cur=mi"
	assert_line "prev=use-context"
	assert_line "line=atest_cmd config use-context mi"
	assert_line "words=atest_cmd config use-context mi"
	assert_line "cword=3"
}

# Regression test for #2254: a `'` in an alias definition used to produce an
# unsourceable wrapper function, aborting the whole completion load.
@test "alias-completion: alias containing a single quote gets a working wrapper" {
	# shellcheck disable=SC2031 # reads the COMP_WORDS this test sets below, not the other test's
	function _probe_complete() { printf '%s\n' "${COMP_WORDS[@]}" > "${BATS_TEST_TMPDIR?}/words"; }
	complete -F _probe_complete probecmd
	alias quoted="probecmd --msg=it's"
	alias plain="probecmd --verbose"

	# The init callback ends a 'read -d ""' at EOF (status 1); see the test above.
	set +e
	load "${BASH_IT?}/completion/available/aliases.completion.bash"
	set -e

	# The quoted alias must not take the unquoted one down with it.
	run complete -p plain quoted
	assert_success
	assert_line "complete -F _alias_completion::plain plain"
	assert_line "complete -F _alias_completion::quoted quoted"

	# The wrapper must be callable and forward the expanded command to the original completion.
	COMP_WORDS=(quoted arg) COMP_CWORD=1 COMP_LINE="quoted arg" COMP_POINT=3
	_alias_completion::quoted quoted arg quoted
	run cat "${BATS_TEST_TMPDIR}/words"
	assert_line --index 0 "probecmd"
	assert_line --index 2 "arg"
}

@test "alias-completion: a command that completes itself gets the words of the alias" {
	function _alias_test_command() {
		printf '%s\n' "args=$*" "line=$(printenv COMP_LINE)" "point=$(printenv COMP_POINT)"
	}
	complete -o nospace -C _alias_test_command ctest_cmd
	alias ctest="ctest_cmd config use-context"

	# The init callback ends a 'read -d ""' at EOF (status 1); see the test above.
	set +e
	load "${BASH_IT?}/completion/available/aliases.completion.bash"
	set -e

	run complete -p ctest
	assert_success
	assert_output "complete -o nospace -F _alias_completion::ctest ctest"

	# shellcheck disable=SC2030,SC2031 # each test sets its own COMP_WORDS
	COMP_WORDS=(ctest mi) COMP_CWORD=1 COMP_LINE="ctest mi" COMP_POINT=8
	COMPREPLY=()
	_alias_completion::ctest ctest mi ctest || true
	run printf '%s\n' "${COMPREPLY[@]}"
	assert_line --index 0 "args=ctest_cmd mi use-context"
	assert_line --index 1 "line=ctest_cmd config use-context mi"
	assert_line --index 2 "point=31"
}

@test "alias-completion: a command that completes itself may take arguments" {
	function _alias_test_command() {
		printf '[%s]' "$@"
	}
	complete -C "_alias_test_command --flag 'two words'" cargs_cmd
	complete -W 'a -C b' cwords_cmd
	alias cargs="cargs_cmd sub" cplain="cargs_cmd" cwords="cwords_cmd sub"

	# The init callback ends a 'read -d ""' at EOF (status 1); see the test above.
	set +e
	load "${BASH_IT?}/completion/available/aliases.completion.bash"
	set -e

	# shellcheck disable=SC2030,SC2031 # each test sets its own COMP_WORDS
	COMP_WORDS=(cargs mi) COMP_CWORD=1 COMP_LINE="cargs mi" COMP_POINT=8
	COMPREPLY=()
	_alias_completion::cargs cargs mi cargs || true
	assert_equal "${COMPREPLY[*]}" "[--flag][two words][cargs_cmd][mi][sub]"

	# shellcheck disable=SC2030,SC2031
	COMP_WORDS=(cplain mi) COMP_CWORD=1 COMP_LINE="cplain mi" COMP_POINT=9
	COMPREPLY=()
	_alias_completion::cplain cplain mi cplain || true
	assert_equal "${COMPREPLY[*]}" "[--flag][two words][cplain][mi][cplain]"

	# "-C" inside a word list is not an option
	run complete -p cwords
	assert_output "complete -W 'a -C b' cwords"
}

@test "alias-completion: an alias that gains arguments is completed anew on reload" {
	function _alias_test_command() {
		printenv COMP_LINE
	}
	complete -C _alias_test_command creload_cmd
	alias creload="creload_cmd"

	set +e
	load "${BASH_IT?}/completion/available/aliases.completion.bash"
	alias creload="creload_cmd sub"
	_bash-it-component-completion-callback-on-init-aliases
	set -e

	# shellcheck disable=SC2030,SC2031
	COMP_WORDS=(creload mi) COMP_CWORD=1 COMP_LINE="creload mi" COMP_POINT=10
	COMPREPLY=()
	_alias_completion::creload creload mi creload || true
	assert_equal "${COMPREPLY[*]}" "creload_cmd sub mi"
}
