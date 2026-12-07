# shellcheck shell=bats

load "${MAIN_BASH_IT_DIR?}/test/test_helper.bash"

function local_setup_file() {
	setup_libs "helpers"
	load "${BASH_IT?}/plugins/available/git.plugin.bash"
}

# Commit `lines` new lines to `file` as `name <email>`.
function commit_as() {
	local name="$1" email="$2" file="$3" lines="$4" i
	for ((i = 1; i <= lines; i++)); do
		printf '%s line %d\n' "${name}" "${i}" >> "${file}"
	done
	git add "${file}"
	GIT_AUTHOR_NAME="${name}" GIT_AUTHOR_EMAIL="${email}" \
		GIT_COMMITTER_NAME="${name}" GIT_COMMITTER_EMAIL="${email}" \
		git commit -q -m "${name}: ${lines} lines"
}

# Print the value of `label` in the `Statistics for: name` section of ${output}.
function stat_for() {
	HEADER="Statistics for: $1" LABEL="$2: " awk '
		BEGIN { header = ENVIRON["HEADER"]; label = ENVIRON["LABEL"] }
		$0 == header { in_section = 1; next }
		/^-+$/       { in_section = 0 }
		in_section && index($0, label) == 1 {
			$0 = substr($0, length(label) + 1)
			gsub(/ /, "")
			print
			exit
		}' <<< "${output}"
}

function local_setup() {
	repo="${BATS_TEST_TMPDIR?}/repo"
	mkdir -p "${repo}"
	cd "${repo}" || return 1
	git init -q
}

@test "plugins git: git_stats outside a repository reports it" {
	cd "${BATS_TEST_TMPDIR?}" || return 1
	run git_stats
	assert_success
	assert_output --partial "you're currently not in a git repository"
}

# NOTE: 'Number of files changed' is not asserted: it counts the blank line from
# `--format=%n` and so reads one too high.
# NOTE: git_stats returns the status of its last `grep -c '^commit'`, which is 1
# when the last author has no merges, so success is not asserted below.
@test "plugins git: git_stats keeps authors sharing a first word separate" {
	commit_as "Avery" a@example.com one.txt 1
	commit_as "Avery [Docs]" b@example.com two.txt 2
	commit_as "Jordan Avery" c@example.com three.txt 3

	run git_stats

	assert_equal "$(stat_for 'Avery' 'Number of lines added')" 1
	assert_equal "$(stat_for 'Avery [Docs]' 'Number of lines added')" 2
	assert_equal "$(stat_for 'Jordan Avery' 'Number of lines added')" 3
	# Each author is reported exactly once, under the full name.
	assert_equal "$(grep -c '^Statistics for: ' <<< "${output}")" 3
}

@test "plugins git: git_stats treats regex metacharacters in names literally" {
	commit_as "A.B" a@example.com dot.txt 1
	commit_as "AxB" b@example.com x.txt 2
	commit_as "Star *" c@example.com star.txt 3
	commit_as "Star" d@example.com plain.txt 4
	commit_as 'Back\slash' e@example.com back.txt 5

	run git_stats

	# `.` must not match any character, `*` must not match a run of anything.
	assert_equal "$(stat_for 'A.B' 'Number of lines added')" 1
	assert_equal "$(stat_for 'AxB' 'Number of lines added')" 2
	assert_equal "$(stat_for 'Star *' 'Number of lines added')" 3
	assert_equal "$(stat_for 'Star' 'Number of lines added')" 4
	assert_equal "$(stat_for 'Back\slash' 'Number of lines added')" 5
}

@test "plugins git: git_stats does not glob-expand author names" {
	touch "${repo}/Star" "${repo}/Other"
	commit_as "*" a@example.com glob.txt 2

	run git_stats
	assert_equal "$(grep -c '^Statistics for: ' <<< "${output}")" 1
	assert_equal "$(stat_for '*' 'Number of lines added')" 2
}

@test "plugins git: git_stats counts one author across several e-mail addresses" {
	commit_as "Avery" a@example.com one.txt 1
	commit_as "Avery" b@example.com two.txt 2

	run git_stats
	assert_equal "$(grep -c '^Statistics for: ' <<< "${output}")" 1
	assert_equal "$(stat_for 'Avery' 'Number of lines added')" 3
}

@test "plugins git: git_stats follows .mailmap, like the commit summary does" {
	commit_as "avery-old" old@example.com one.txt 1
	commit_as "Avery" new@example.com two.txt 2
	printf 'Avery <new@example.com> avery-old <old@example.com>\n' > .mailmap

	run git_stats
	assert_equal "$(grep -c '^Statistics for: ' <<< "${output}")" 1
	assert_equal "$(stat_for 'Avery' 'Number of lines added')" 3
}

@test "plugins git: git_stats counts merges per author" {
	commit_as "Avery" a@example.com base.txt 1
	git checkout -q -b topic
	commit_as "Jordan Avery" b@example.com topic.txt 1
	git checkout -q -
	commit_as "Avery" a@example.com main.txt 1
	GIT_AUTHOR_NAME="Avery" GIT_AUTHOR_EMAIL=a@example.com \
		GIT_COMMITTER_NAME="Avery" GIT_COMMITTER_EMAIL=a@example.com \
		git merge -q --no-ff -m merge topic

	run git_stats
	assert_equal "$(stat_for 'Avery' 'Number of merges')" 1
	assert_equal "$(stat_for 'Jordan Avery' 'Number of merges')" 0
}

@test "plugins git: git_stats accepts -w, -M and -C together, and under set -u" {
	commit_as "Avery" a@example.com one.txt 1
	commit_as "Jordan Avery" b@example.com two.txt 2

	run git_stats -w -M -C
	assert_equal "$(stat_for 'Jordan Avery' 'Number of lines added')" 2

	run bash -c 'set -u; source "$1"; git_stats' _ "${BASH_IT?}/plugins/available/git.plugin.bash"
	assert_output --partial 'Statistics for: Jordan Avery'
}
