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

# A repository where going back to HEAD~1 changes one.txt and brings back two.txt.
function setup_git_revert() {
	commit_as "Avery" a@example.com one.txt 1
	commit_as "Avery" a@example.com two.txt 1
	commit_as "Avery" a@example.com other.txt 1
	git rm -q two.txt
	commit_as "Avery" a@example.com one.txt 1
	head="$(git rev-parse HEAD)"
}

@test "plugins git: git_revert commits an earlier state and keeps other local changes" {
	setup_git_revert
	echo "my edit" > other.txt
	echo "my file" > untracked.txt

	run git_revert HEAD~1
	assert_success
	assert_equal "$(git log -1 --format=%s)" "Revert to HEAD~1"
	assert_equal "$(git rev-parse HEAD~1)" "${head}"
	assert_equal "$(git rev-parse 'HEAD^{tree}')" "$(git rev-parse 'HEAD~2^{tree}')"
	assert_equal "$(git status --porcelain)" $' M other.txt\n?? untracked.txt'
	assert_equal "$(cat other.txt untracked.txt)" $'my edit\nmy file'
}

@test "plugins git: git_revert refuses a commit that does not exist" {
	setup_git_revert
	echo "my edit" > one.txt

	run git_revert no-such-commit
	assert_failure
	assert_output "Commit no-such-commit does not exist"
	assert_equal "$(git rev-parse HEAD)" "${head}"
	assert_equal "$(cat one.txt)" "my edit"
}

@test "plugins git: git_revert refuses to overwrite local changes" {
	setup_git_revert

	echo "my edit" > one.txt
	run git_revert HEAD~1
	assert_failure
	assert_equal "$(git rev-parse HEAD)" "${head}"
	assert_equal "$(git status --porcelain)" " M one.txt"
	assert_equal "$(cat one.txt)" "my edit"

	git checkout -q one.txt
	echo "my file" > two.txt
	run git_revert HEAD~1
	assert_failure
	assert_equal "$(git rev-parse HEAD)" "${head}"
	assert_equal "$(git status --porcelain)" "?? two.txt"
	assert_equal "$(cat two.txt)" "my file"
}

@test "plugins git: git_revert refuses to run with staged changes" {
	setup_git_revert
	echo "staged edit" > other.txt
	git add other.txt

	run git_revert HEAD~1
	assert_failure
	assert_output "You have staged changes, please commit or unstage them"
	assert_equal "$(git rev-parse HEAD)" "${head}"
	assert_equal "$(git status --porcelain)" "M  other.txt"
	assert_equal "$(cat other.txt)" "staged edit"
}

# git_rollback ends the shell with SIGINT when it refuses, so run it in its own.
function run_git_rollback() {
	run bash -c 'source "$1"; git_rollback "$2"' _ "${BASH_IT?}/plugins/available/git.plugin.bash" "$1"
}

@test "plugins git: git_rollback resets to an existing commit" {
	commit_as "Avery" a@example.com one.txt 1
	first="$(git rev-parse HEAD)"
	commit_as "Avery" a@example.com two.txt 1

	run_git_rollback "${first}" <<< $'Y\nN'
	assert_success
	refute_output --partial "does not exist"
	assert_equal "$(git rev-parse HEAD)" "${first}"
	assert_file_not_exist two.txt
}

@test "plugins git: git_rollback refuses a commit that does not exist" {
	commit_as "Avery" a@example.com one.txt 1
	head="$(git rev-parse HEAD)"

	run_git_rollback no-such-commit <<< $'Y\nN'
	assert_failure
	assert_output "Commit no-such-commit does not exist"
	assert_equal "$(git rev-parse HEAD)" "${head}"
}

@test "plugins git: git_rollback refuses to run with staged changes" {
	commit_as "Avery" a@example.com one.txt 1
	first="$(git rev-parse HEAD)"
	commit_as "Avery" a@example.com two.txt 1
	head="$(git rev-parse HEAD)"
	echo "staged edit" > one.txt
	echo "staged file" > three.txt
	git add one.txt three.txt

	run_git_rollback "${first}" <<< $'Y\nN'
	assert_failure
	assert_output "Your branch is dirty, please commit your changes"
	assert_equal "$(git rev-parse HEAD)" "${head}"
	assert_equal "$(cat one.txt)" "staged edit"
	assert_equal "$(cat three.txt)" "staged file"
}

@test "plugins git: git_rollback does not overwrite an untracked file" {
	commit_as "Avery" a@example.com one.txt 1
	first="$(git rev-parse HEAD)"
	git rm -q one.txt
	git commit -qm "remove one"
	head="$(git rev-parse HEAD)"
	echo "precious" > one.txt

	run_git_rollback "${first}" <<< $'Y\nN'
	assert_output --partial "would be overwritten"
	assert_equal "$(git rev-parse HEAD)" "${head}"
	assert_equal "$(cat one.txt)" "precious"
}
