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

# Each archive must be extracted next to itself, not into the first one's
# directory. The exact depth below each directory is platform-dependent,
# so only the directory an extracted file ends up under is checked.
function assert_extracted_in_place() {
	local first="$1" second="$2"
	run find "${first}" -name 'one.txt'
	assert_output --partial "${first}/"
	run find "${second}" -name 'two.txt'
	assert_output --partial "${second}/"
	run find "${first}" -name 'two.txt'
	assert_output ''
}

# Enable `set -u` for the subshell `run` executes this in, and nowhere else.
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

	assert_extracted_in_place "${first}" "${second}"
}

@test 'plugins extract: extract() passes -v on for every archive' {
	local first="${BATS_TEST_TMPDIR?}/first" second="${BATS_TEST_TMPDIR?}/second"
	make_tar_gz "${first}" one
	make_tar_gz "${second}" two

	run extract -v "${first}/one.tar.gz" "${second}/two.tar.gz"
	refute_output --partial 'readonly variable'
	# `-v` reaches the extractor, and it still does so for the second archive
	assert_output --partial 'one/one.txt'
	assert_output --partial 'two/two.txt'

	assert_extracted_in_place "${first}" "${second}"
}

@test 'plugins extract: extract() accepts -v more than once' {
	local first="${BATS_TEST_TMPDIR?}/first" second="${BATS_TEST_TMPDIR?}/second"
	make_tar_gz "${first}" one
	make_tar_gz "${second}" two

	run extract -v -v "${first}/one.tar.gz" "${second}/two.tar.gz"
	refute_output --partial 'verbose: readonly variable'
	assert_output --partial 'one/one.txt'
	assert_output --partial 'two/two.txt'

	assert_extracted_in_place "${first}" "${second}"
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

	assert_extracted_in_place "${first}" "${second}"
}

@test 'plugins extract: pkg destination removes only the last suffix' {
	local archive="${BATS_TEST_TMPDIR?}/my package.pkg.pkg"
	touch "$archive"
	# shellcheck disable=SC2329
	pkgutil() { printf '<%s>\n' "$@"; }

	run extract "$archive"
	assert_success
	assert_output "<--expand>
<$archive>
<${archive%.pkg}>"
}

@test 'plugins extract: deb destination removes only the last suffix' {
	local archive="${BATS_TEST_TMPDIR?}/my package.deb.deb"
	touch "$archive"
	# shellcheck disable=SC2329
	dpkg-deb() { printf '<%s>\n' "$@"; }

	run extract -v "$archive"
	assert_success
	assert_output "<-xv>
<$archive>
<${archive%.deb}>"
}

@test 'plugins extract: pax.gz is unpacked after decompression' {
	local archive="${BATS_TEST_TMPDIR?}/my archive.pax"
	printf 'archive content\n' > "$archive"
	gzip "$archive"
	# shellcheck disable=SC2329
	pax() {
		[[ $1 == -r && $2 == -f ]] || return 1
		cat "$3"
	}

	run extract "${archive}.gz"
	assert_success
	assert_output 'archive content'
}
