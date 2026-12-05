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
