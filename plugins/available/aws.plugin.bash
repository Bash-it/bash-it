# shellcheck shell=bash
cite about-plugin
about-plugin 'AWS helper functions'
url "https://aws.amazon.com/"

AWS_CONFIG_FILE="${AWS_CONFIG_FILE:-$HOME/.aws/config}"
AWS_SHARED_CREDENTIALS_FILE="${AWS_SHARED_CREDENTIALS_FILE:-$HOME/.aws/credentials}"

function awskeys {
	about 'helper function for AWS credentials file'
	group 'aws'

	if [[ ! -f "${AWS_SHARED_CREDENTIALS_FILE}" ]]; then
		echo "AWS credentials file not found"
		return 1
	fi

	if [[ $# -eq 1 ]] && [[ "$1" = "list" ]]; then
		__awskeys_list "$2"
	elif [[ $# -eq 1 ]] && [[ "$1" = "unset" ]]; then
		__awskeys_unset "$2"
	elif [[ $# -eq 2 ]] && [[ "$1" = "show" ]]; then
		__awskeys_show "$2"
	elif [[ $# -eq 2 ]] && [[ "$1" = "export" ]]; then
		__awskeys_export "$2"
	else
		__awskeys_help
	fi
}

function __awskeys_help {
	echo -e "Usage: awskeys [COMMAND] [profile]\n"
	echo -e "Helper to AWS credentials file.\n"
	echo -e "Commands:\n"
	echo "   help    Show this help message"
	echo "   list    List available AWS credentials profiles"
	echo "   show    Show the AWS keys associated to a credentials profile"
	echo "   export  Export an AWS credentials profile keys as environment variables"
	echo "   unset   Unset the AWS keys variables from the environment"
}

function __awskeys_get {
	# Only look inside the section of the given profile, not at the ones after it.
	command awk -v profile="$1" '
		/^[ \t]*\[/ {
			gsub(/^[ \t]*\[[ \t]*|[ \t]*\].*$/, "")
			found = ($0 == profile)
			next
		}
		found && /^[ \t]*aws_(access_key_id|secret_access_key|session_token)[ \t]*=/
	' "${AWS_SHARED_CREDENTIALS_FILE}"
}

function __awskeys_list {
	local credentials_list
	credentials_list="$(
		grep -E '^\[ *[a-zA-Z0-9_-]+ *\][[:space:]]*$' "${AWS_SHARED_CREDENTIALS_FILE}"
		grep "\[profile" "${AWS_CONFIG_FILE}" | sed "s|\[profile |\[|g" | sort -u
	)"
	if [[ -n "${credentials_list}" ]]; then
		echo -e "Available credentials profiles:\n"
		for profile in ${credentials_list}; do
			echo "    $(echo "${profile}" | tr -d "[]\r")"
		done
		echo
	else
		echo "No profiles found in credentials file"
	fi
}

function __awskeys_show {
	local p_keys
	p_keys="$(__awskeys_get "$1")"
	if [[ -n "${p_keys}" ]]; then
		echo "${p_keys}"
	else
		echo "Profile $1 not found in credentials file"
	fi
}

function __awskeys_export {
	if __awskeys_list | command grep -xF -- "    $1" > /dev/null; then
		local p_key key
		__awskeys_unset # don't mix with the keys of a previously exported profile
		while IFS= read -r p_key; do
			key="${p_key%%=*}"
			export "$(echo "${key}" | tr "[:lower:]" "[:upper:]")=${p_key#*=}"
		done < <(__awskeys_get "$1" | tr -d " \t\r")
		export AWS_PROFILE="$1"
	else
		echo "Profile $1 not found in credentials file"
	fi
}

function __awskeys_unset {
	unset AWS_PROFILE AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
}

function __awskeys_comp {
	local cur prev opts line
	COMPREPLY=()
	cur="${COMP_WORDS[COMP_CWORD]}"
	prev="${COMP_WORDS[COMP_CWORD - 1]}"

	opts="help list show export unset"

	case "${prev}" in
		help | list | unset)
			return 0
			;;
		show | export)
			local profile_list
			profile_list="$(__awskeys_list | grep "    ")"
			while IFS='' read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "${profile_list}" -- "${cur}")
			return 0
			;;
	esac

	while IFS='' read -r line; do COMPREPLY+=("$line"); done < <(compgen -W "${opts}" -- "${cur}")

	return 0
}

complete -F __awskeys_comp awskeys
