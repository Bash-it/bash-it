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

@test "plugins dirs: S rejects a name that is not a variable name" {
	local name
	for name in '' 'a b' 'a/b' 'my-proj' '1st' '.*'; do
		run S "${name}"
		assert_failure
		assert_output --partial 'invalid bookmark name'
	done

	run cat "${BASH_IT_DIRS_BKS}"
	assert_equal "${#lines[@]}" 3
}

@test "plugins dirs: R takes the name literally, not as a pattern" {
	run R '.*'
	assert_success
	run R 'we.'
	assert_success

	run cat "${BASH_IT_DIRS_BKS}"
	assert_equal "${#lines[@]}" 3
}

@test "plugins dirs: R removes an entry that S would now reject" {
	echo 'my-proj="/srv/proj"' >> "${BASH_IT_DIRS_BKS}"

	run R my-proj
	assert_success

	run cat "${BASH_IT_DIRS_BKS}"
	refute_output --partial 'my-proj'
	assert_equal "${#lines[@]}" 3
}

@test "plugins dirs: S and R fail and keep the bookmarks when mv fails" {
	mkdir "${BATS_TEST_TMPDIR?}/bin"
	printf '#!/bin/sh\nexit 1\n' > "${BATS_TEST_TMPDIR?}/bin/mv"
	chmod +x "${BATS_TEST_TMPDIR?}/bin/mv"

	PATH="${BATS_TEST_TMPDIR?}/bin:${PATH}" run S web
	assert_failure
	PATH="${BATS_TEST_TMPDIR?}/bin:${PATH}" run R web
	assert_failure

	run cat "${BASH_IT_DIRS_BKS}"
	assert_line --index 0 'web="/srv/web"'
	assert_equal "${#lines[@]}" 3
}

@test "plugins dirs: S saves a directory name with shell characters without running it" {
	# shellcheck disable=SC2016 # the name must stay literal
	local dir="${BATS_TEST_TMPDIR?}/"'a $(touch ran1) `touch ran2` "q" \b $HOME'
	mkdir "${dir}"
	cd "${dir}" || return 1

	S odd

	assert_file_not_exist "${dir}/ran1"
	assert_file_not_exist "${dir}/ran2"
	# shellcheck disable=SC2154 # assigned by sourcing the bookmarks file
	assert_equal "${odd}" "${dir}"
}
