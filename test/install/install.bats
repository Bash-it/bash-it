# shellcheck shell=bats

load "${MAIN_BASH_IT_DIR?}/test/test_helper.bash"

function local_setup() {
	export HOME="${BATS_TEST_TMPDIR?}"
}

function local_setup_file() {
	export BASH_IT_CONFIG_FILE=.bashrc
}

@test "install: verify that the install script exists" {
	assert_file_exist "${BASH_IT?}/install.sh"
}

@test "install: run the install script silently" {
	cd "$BASH_IT"

	run ./install.sh --silent
	assert_success
}

@test "install: verify that the config file is created" {
	cd "$BASH_IT"

	run ./install.sh --silent
	assert_success

	assert_file_exist "$HOME/$BASH_IT_CONFIG_FILE"
}

@test "install: abort when the configuration directory cannot be created" {
	cd "$BASH_IT"

	touch "$HOME/file"
	export BASH_IT_CONFIG_FILE=file/sub/.bashrc

	run ./install.sh --silent
	assert_failure
	assert_output --partial "Bash-it installation aborted"
	assert_output --partial "BASH_IT_CONFIG_FILE=file/sub/.bashrc"
	refute_output --partial "Installation finished successfully"
}

@test "install: no-modify-config skips creating the configuration directory" {
	cd "$BASH_IT"

	touch "$HOME/file"
	export BASH_IT_CONFIG_FILE=file/sub/.bashrc

	run ./install.sh --silent --no-modify-config
	assert_success
	refute_output --partial "mkdir:"
}

@test "install: verify default plugins are enabled" {
	cd "$BASH_IT"

	run ./install.sh --silent
	assert_success

	assert_link_exist "${BASH_IT?}/enabled/750---general.aliases.bash"
	assert_link_exist "${BASH_IT?}/enabled/250---base.plugin.bash"
	assert_link_exist "${BASH_IT?}/enabled/800---aliases.completion.bash"
	assert_link_exist "${BASH_IT?}/enabled/350---bash-it.completion.bash"
	assert_link_exist "${BASH_IT?}/enabled/325---system.completion.bash"
}

@test "install: verify that a backup file is created" {
	local md5_orig md5_bak
	cd "${BASH_IT?}"

	touch "$HOME/$BASH_IT_CONFIG_FILE"
	echo "test file content" > "$HOME/$BASH_IT_CONFIG_FILE"
	md5_orig=$(md5sum "$HOME/$BASH_IT_CONFIG_FILE" | awk '{print $1}')

	run ./install.sh --silent

	assert_file_exist "$HOME/$BASH_IT_CONFIG_FILE"
	assert_file_exist "$HOME/$BASH_IT_CONFIG_FILE.bak"

	md5_bak=$(md5sum "$HOME/$BASH_IT_CONFIG_FILE.bak" | awk '{print $1}')

	assert_equal "$md5_orig" "$md5_bak"
}

@test "install: verify that silent and interactive can not be used at the same time" {
	cd "$BASH_IT"

	run ./install.sh --silent --interactive

	assert_failure
}

@test "install: verify that no-modify-config and append-to-config can not be used at the same time" {
	cd "$BASH_IT"

	run ./install.sh --silent --no-modify-config --append-to-config

	assert_failure
}

@test "install: verify that the template is appended" {
	cd "$BASH_IT"

	touch "$HOME/$BASH_IT_CONFIG_FILE"
	echo "test file content" > "$HOME/$BASH_IT_CONFIG_FILE"

	run ./install.sh --silent --append-to-config

	assert_file_exist "$HOME/$BASH_IT_CONFIG_FILE"
	assert_file_exist "$HOME/$BASH_IT_CONFIG_FILE.bak"

	run cat "$HOME/$BASH_IT_CONFIG_FILE"

	assert_line "test file content"
	# shellcheck disable=SC2016
	assert_line 'source "${BASH_IT?}/bash_it.sh"'
}

@test "install: template .profile appended" {
	cd "$BASH_IT"

	touch "$HOME/.profile"
	echo "test file content" > "$HOME/.profile"

	run ./install.sh --silent
	assert_success

	assert_file_exist "$HOME/.profile"
	assert_file_not_exist "$HOME/.bash_profile"

	run cat "$HOME/.profile"

	assert_line "test file content"
	# shellcheck disable=SC2016
	assert_output --partial 'source "$HOME/.bashrc"'

	run bash -n "$HOME/.profile"
	assert_success
}

@test "install: template .bash_profile appended" {
	cd "$BASH_IT"

	touch "$HOME/.bash_profile"
	echo "test file content" > "$HOME/.bash_profile"
	echo "test file content" > "$HOME/.profile"

	run ./install.sh --silent
	assert_success

	assert_file_exist "$HOME/.bash_profile"

	run cat "$HOME/.bash_profile"

	assert_line "test file content"
	# shellcheck disable=SC2016
	assert_output --partial 'source "$HOME/.bashrc"'

	run cat "$HOME/.profile"
	assert_output "test file content"
}

@test "install: template .bash_profile created" {
	cd "$BASH_IT"

	run ./install.sh --silent
	assert_success

	assert_file_exist "$HOME/.bash_profile"

	run cat "$HOME/.bash_profile"

	# shellcheck disable=SC2016
	assert_line --partial 'source "$HOME/.bashrc"'
}

@test "install: validate .bash_profile template sytax" {
	cd "$BASH_IT"

	run ./install.sh --silent
	assert_success

	assert_file_exists "$HOME/.bash_profile"

	run bash -n "$HOME/.bash_profile"
	assert_success
}

@test "install: validate .profile template sytax" {
	cd "$BASH_IT"

	touch "$HOME/.profile"
	run ./install.sh --silent
	assert_success

	assert_file_exists "$HOME/.profile"

	run bash -n "$HOME/.profile"
	assert_success
}

@test "install: profile without trailing newline is not corrupted" {
	cd "$BASH_IT"

	printf 'export TEST_VAR=1' > "$HOME/.profile"

	run ./install.sh --silent
	assert_success

	run cat "$HOME/.profile"
	assert_line 'export TEST_VAR=1'
}

@test "install: profile sourcing is not appended twice" {
	cd "$BASH_IT"

	echo "test file content" > "$HOME/.profile"

	run ./install.sh --silent
	assert_success
	run ./install.sh --silent --overwrite-backup
	assert_success

	run grep -c 'Source .bashrc' "$HOME/.profile"
	assert_output 1
}

@test "install: prompts at end of input take their defaults" {
	cd "$BASH_IT"

	run ./install.sh < /dev/null
	assert_success
	assert_file_exist "$HOME/$BASH_IT_CONFIG_FILE"
}
