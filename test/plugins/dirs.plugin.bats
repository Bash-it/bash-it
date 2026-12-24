# shellcheck shell=bats

load "${MAIN_BASH_IT_DIR?}/test/test_helper.bash"

function local_setup_file() {
	setup_libs "helpers"
}

function local_setup() {
	export BASH_IT_DIRS_BKS="${BATS_TEST_TMPDIR?}/dirs"
	printf '%s\n' 'web="/srv/web"' 'webapp="/srv/app"' 'logs="/srv/web/logs"' > "${BASH_IT_DIRS_BKS}"
	load "${BASH_IT?}/plugins/available/dirs.plugin.bash"
}

@test "plugins dirs: S replaces only the bookmark with the same name" {
	cd "${BATS_TEST_TMPDIR?}" || return 1
	S web

	run cat "${BASH_IT_DIRS_BKS}"
	assert_line --index 0 'webapp="/srv/app"'
	assert_line --index 1 'logs="/srv/web/logs"'
	assert_line --index 2 "web=\"${PWD}\""
	assert_equal "${#lines[@]}" 3
}

@test "plugins dirs: R removes only the bookmark with the same name" {
	R web

	run cat "${BASH_IT_DIRS_BKS}"
	assert_line --index 0 'webapp="/srv/app"'
	assert_line --index 1 'logs="/srv/web/logs"'
	assert_equal "${#lines[@]}" 2
}

@test "plugins dirs: S and R keep the bookmarks when the name is not usable" {
	run S a/b
	assert_failure
	run R a/b
	assert_failure

	run cat "${BASH_IT_DIRS_BKS}"
	assert_equal "${#lines[@]}" 3
}
