# shellcheck shell=bats

load "${MAIN_BASH_IT_DIR?}/test/test_helper.bash"

function local_setup_file() {
	setup_libs "helpers"
	load "${BASH_IT?}/plugins/available/extract.plugin.bash"
}

function make_tar_gz() {
	local dir="$1" name="$2"
	mkdir -p "${dir}/${name}"
	echo "${name}" > "${dir}/${name}/${name}.txt"
	tar -czf "${dir}/${name}.tar.gz" -C "${dir}" "${name}"
	rm -rf "${dir:?}/${name}"
}

# Enable `set -u` only for the subshell `run` executes this in.
function extract_nounset() {
	set -u
	extract "$@"
}

@test 'plugins extract: extract() extracts every archive given' {
	local first="${BATS_TEST_TMPDIR?}/first" second="${BATS_TEST_TMPDIR?}/second"
	make_tar_gz "${first}" one
	make_tar_gz "${second}" two

	run extract "${first}/one.tar.gz" "${second}/two.tar.gz"
	refute_output --partial 'readonly variable'

	# Each archive must be extracted next to itself, not into the first one's directory
	run find "${first}" -name 'one.txt'
	assert_output --partial "${first}/"
	run find "${second}" -name 'two.txt'
	assert_output --partial "${second}/"
	run find "${first}" -name 'two.txt'
	assert_output ''
}

@test 'plugins extract: extract() passes -v on for every archive' {
	local first="${BATS_TEST_TMPDIR?}/first" second="${BATS_TEST_TMPDIR?}/second"
	make_tar_gz "${first}" one
	make_tar_gz "${second}" two

	run extract -v "${first}/one.tar.gz" "${second}/two.tar.gz"
	refute_output --partial 'readonly variable'
	# `-v` reaches the extractor, and it does so for the second archive too
	assert_output --partial 'one/one.txt'
	assert_output --partial 'two/two.txt'
	assert_file_exist "${first}/one/one/one.txt"
	assert_file_exist "${second}/two/two/two.txt"
}

@test 'plugins extract: extract() accepts -v more than once' {
	local first="${BATS_TEST_TMPDIR?}/first" second="${BATS_TEST_TMPDIR?}/second"
	make_tar_gz "${first}" one
	make_tar_gz "${second}" two

	run extract -v -v "${first}/one.tar.gz" "${second}/two.tar.gz"
	refute_output --partial 'verbose: readonly variable'
	assert_output --partial 'one/one.txt'
	assert_output --partial 'two/two.txt'
	assert_file_exist "${first}/one/one/one.txt"
	assert_file_exist "${second}/two/two/two.txt"
}

@test 'plugins extract: extract() works under set -u without -v' {
	local first="${BATS_TEST_TMPDIR?}/first" second="${BATS_TEST_TMPDIR?}/second"
	make_tar_gz "${first}" one
	make_tar_gz "${second}" two

	run extract_nounset "${first}/one.tar.gz" "${second}/two.tar.gz"
	assert_success
	refute_output --partial 'unbound variable'
	# Without `-v` the extractor should stay quiet
	refute_output --partial 'one/one.txt'
	assert_file_exist "${first}/one/one/one.txt"
	assert_file_exist "${second}/two/two/two.txt"
}
