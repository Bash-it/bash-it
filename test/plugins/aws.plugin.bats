# shellcheck shell=bats

load "${MAIN_BASH_IT_DIR?}/test/test_helper.bash"

function local_setup_file() {
	setup_libs "helpers"
	load "${BASH_IT?}/plugins/available/aws.plugin.bash"
}

function local_setup() {
	unset AWS_PROFILE AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
	AWS_CONFIG_FILE="${BATS_TEST_TMPDIR?}/config"
	AWS_SHARED_CREDENTIALS_FILE="${BATS_TEST_TMPDIR?}/credentials"
	touch "${AWS_CONFIG_FILE}"
	cat > "${AWS_SHARED_CREDENTIALS_FILE}" << EOF
[default]
aws_access_key_id = id-default
aws_secret_access_key = secret-default

[work]
aws_access_key_id = id-work
aws_secret_access_key = secret/work+1
aws_session_token = token-work==
EOF
}

@test 'plugins aws: awskeys show prints every key of the profile, and only those' {
	run awskeys show work
	assert_success
	assert_line -n 0 'aws_access_key_id = id-work'
	assert_line -n 1 'aws_secret_access_key = secret/work+1'
	assert_line -n 2 'aws_session_token = token-work=='

	run awskeys show default
	assert_success
	assert_line -n 0 'aws_access_key_id = id-default'
	assert_line -n 1 'aws_secret_access_key = secret-default'
	refute_output --partial 'work'
}

@test 'plugins aws: awskeys export sets every key of the profile, and only those' {
	awskeys export work
	assert_equal "${AWS_PROFILE-}" 'work'
	assert_equal "${AWS_ACCESS_KEY_ID-}" 'id-work'
	assert_equal "${AWS_SECRET_ACCESS_KEY-}" 'secret/work+1'
	assert_equal "${AWS_SESSION_TOKEN-}" 'token-work=='

	awskeys export default
	assert_equal "${AWS_PROFILE-}" 'default'
	assert_equal "${AWS_ACCESS_KEY_ID-}" 'id-default'
	assert_equal "${AWS_SECRET_ACCESS_KEY-}" 'secret-default'
	assert_equal "${AWS_SESSION_TOKEN-unset}" 'unset'
}

@test 'plugins aws: awskeys export rejects a partial profile name' {
	awskeys export work
	run awskeys export wor
	assert_output 'Profile wor not found in credentials file'
	awskeys export wor
	assert_equal "${AWS_PROFILE-}" 'work'
	assert_equal "${AWS_ACCESS_KEY_ID-}" 'id-work'
}

@test 'plugins aws: awskeys accepts a credentials file with CRLF line endings' {
	printf '[work]\r\naws_access_key_id = id-crlf\r\naws_secret_access_key = secret-crlf\r\n' > "${AWS_SHARED_CREDENTIALS_FILE?}"
	awskeys export work
	assert_equal "${AWS_ACCESS_KEY_ID-}" 'id-crlf'
	assert_equal "${AWS_SECRET_ACCESS_KEY-}" 'secret-crlf'
}

@test 'plugins aws: completion offers commands and profiles' {
	COMP_WORDS=(awskeys ex) COMP_CWORD=1
	__awskeys_comp
	assert_equal "${COMPREPLY[*]}" 'export'

	COMP_WORDS=(awskeys export wo) COMP_CWORD=2
	__awskeys_comp
	assert_equal "${COMPREPLY[*]}" 'work'
}
