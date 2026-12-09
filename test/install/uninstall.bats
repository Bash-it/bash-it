# shellcheck shell=bats
# shellcheck disable=SC2030,SC2031 # intended behavior for BATS

load "${MAIN_BASH_IT_DIR?}/test/test_helper.bash"

function local_setup() {
	export HOME="${BATS_TEST_TMPDIR?}"
}

@test "uninstall: verify that the uninstall script exists" {
	assert_file_exist "${BASH_IT?}/uninstall.sh"
}

@test "uninstall: run the uninstall script with existing backup 'bashrc'" {
	local md5_bak md5_conf
	export BASH_IT_CONFIG_FILE=.bashrc

	echo "test file content for backup" > "${HOME?}/$BASH_IT_CONFIG_FILE.bak"
	echo "test file content for original BASH_IT file" > "${HOME?}/$BASH_IT_CONFIG_FILE"
	md5_bak=$(md5sum "${HOME?}/$BASH_IT_CONFIG_FILE.bak" | awk '{print $1}')

	run "${BASH_IT?}/uninstall.sh"
	assert_success
	assert_output --partial "Your original ~/$BASH_IT_CONFIG_FILE has been restored."

	assert_file_not_exist "${HOME?}/$BASH_IT_CONFIG_FILE.uninstall"
	assert_file_not_exist "${HOME?}/$BASH_IT_CONFIG_FILE.bak"
	assert_file_exist "${HOME?}/$BASH_IT_CONFIG_FILE"

	md5_conf=$(md5sum "${HOME?}/$BASH_IT_CONFIG_FILE" | awk '{print $1}')

	assert_equal "$md5_bak" "$md5_conf"
}

@test "uninstall: preserve the backup and report a restore failure" {
	export BASH_IT_CONFIG_FILE=.bashrc
	printf '%s\n' "export BASH_IT=/current" > "$HOME/.bashrc"
	printf '%s\n' "original configuration" > "$HOME/.bashrc.bak"

	mkdir "$HOME/bin"
	cat > "$HOME/bin/cp" << 'SH'
#!/usr/bin/env bash
if [[ $1 == -a ]]; then
	exit 27
fi
exec "$REAL_CP" "$@"
SH
	chmod +x "$HOME/bin/cp"
	export REAL_CP
	REAL_CP=$(command -v cp)
	PATH="$HOME/bin:$PATH" run bash "${BASH_IT?}/uninstall.sh"

	assert_equal "$status" 27
	refute_output --partial "Uninstallation finished successfully"
	assert_equal "$(cat "$HOME/.bashrc.bak")" "original configuration"
	assert_equal "$(cat "$HOME/.bashrc")" "export BASH_IT=/current"
}

@test "uninstall: report a failure to move the config when there is no backup" {
	export BASH_IT_CONFIG_FILE=.bashrc
	printf '%s\n' "export BASH_IT=/current" > "$HOME/.bashrc"

	mkdir "$HOME/bin"
	printf '#!/usr/bin/env bash\nexit 27\n' > "$HOME/bin/mv"
	chmod +x "$HOME/bin/mv"
	PATH="$HOME/bin:$PATH" run bash "${BASH_IT?}/uninstall.sh"

	assert_equal "$status" 27
	refute_output --partial "Uninstallation finished successfully"
	assert_equal "$(cat "$HOME/.bashrc")" "export BASH_IT=/current"
}

@test "uninstall: run the uninstall script with existing backup 'bash_profile'" {
	local md5_bak md5_conf
	export BASH_IT_CONFIG_FILE=.bash_profile

	echo "test file content for backup file" > "${HOME?}/$BASH_IT_CONFIG_FILE.bak"
	echo "test file content for original BASH_IT file" > "${HOME?}/$BASH_IT_CONFIG_FILE"
	md5_bak=$(md5sum "${HOME?}/$BASH_IT_CONFIG_FILE.bak" | awk '{print $1}')

	run "${BASH_IT?}/uninstall.sh"
	assert_success

	assert_file_not_exist "${HOME?}/$BASH_IT_CONFIG_FILE.uninstall"
	assert_file_not_exist "${HOME?}/$BASH_IT_CONFIG_FILE.bak"
	assert_file_exist "${HOME?}/$BASH_IT_CONFIG_FILE"

	md5_conf=$(md5sum "${HOME?}/$BASH_IT_CONFIG_FILE" | awk '{print $1}')

	assert_equal "$md5_bak" "$md5_conf"
}

@test "uninstall: run the uninstall script without existing backup 'bashrc" {
	local md5_orig md5_uninstall
	export BASH_IT_CONFIG_FILE=.bashrc

	echo "test file content for original BASH_IT file" > "${HOME?}/$BASH_IT_CONFIG_FILE"
	md5_orig=$(md5sum "${HOME?}/$BASH_IT_CONFIG_FILE" | awk '{print $1}')

	run "${BASH_IT?}/uninstall.sh"
	assert_success

	assert_file_exist "${HOME?}/$BASH_IT_CONFIG_FILE.uninstall"
	assert_file_not_exist "${HOME?}/$BASH_IT_CONFIG_FILE.bak"
	assert_file_not_exist "${HOME?}/$BASH_IT_CONFIG_FILE"

	md5_uninstall=$(md5sum "${HOME?}/$BASH_IT_CONFIG_FILE.uninstall" | awk '{print $1}')

	assert_equal "$md5_orig" "$md5_uninstall"
}

@test "uninstall: run the uninstall script without existing backup 'bash_profile" {
	local md5_orig md5_uninstall
	export BASH_IT_CONFIG_FILE=.bash_profile

	echo "test file content for original BASH_IT file" > "${HOME?}/$BASH_IT_CONFIG_FILE"
	md5_orig=$(md5sum "${HOME?}/$BASH_IT_CONFIG_FILE" | awk '{print $1}')

	run "${BASH_IT?}/uninstall.sh"

	assert_success

	assert_file_exist "${HOME?}/$BASH_IT_CONFIG_FILE.uninstall"
	assert_file_not_exist "${HOME?}/$BASH_IT_CONFIG_FILE.bak"
	assert_file_not_exist "${HOME?}/$BASH_IT_CONFIG_FILE"

	md5_uninstall=$(md5sum "${HOME?}/$BASH_IT_CONFIG_FILE.uninstall" | awk '{print $1}')

	assert_equal "$md5_orig" "$md5_uninstall"
}

@test "uninstall: detect config file when BASH_IT_CONFIG_FILE is unset" {
	unset BASH_IT_CONFIG_FILE

	echo "test file content for backup" > "${HOME?}/.bashrc.bak"
	echo "BASH_IT test file content" > "${HOME?}/.bashrc"

	run "${BASH_IT?}/uninstall.sh"
	assert_success
	assert_output --partial "Your original ~/.bashrc has been restored."
}
