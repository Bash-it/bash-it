# shellcheck shell=bash
#
# Displays the prompt from each _Bash It_ theme.

function _bash-it-preview() {
	local -x BASH_IT_THEME BASH_IT_LOG_LEVEL # -x: the preview shell must inherit them
	local -a themes=()
	local theme IFS=$'\n' cur

	# bash-it passes an empty argument by default, and completion offers "all".
	if [[ $# -gt 1 || (-n "${1:-}" && "$1" != "all") ]]; then
		themes=("$@")
	else
		# Bash 3.2 can join the names when stripping prefixes from the whole array.
		for theme in "${BASH_IT?}/themes"/*/*.theme.bash; do
			theme="${theme##*/}"
			themes+=("${theme%.theme.bash}")
		done
	fi

	if [[ ${COMP_CWORD:-} -gt '0' ]]; then
		cur="${COMP_WORDS[COMP_CWORD]}"
		read -d '' -ra COMPREPLY < <(compgen -W "all${IFS}${themes[*]}" -- "${cur}")
		return
	fi
	printf '\n\n\t%s\n\n' "Previewing Bash-it Themes"

	# shellcheck disable=SC2034
	for BASH_IT_THEME in "${themes[@]}"; do
		BASH_IT_LOG_LEVEL=0
		bash --init-file "${BASH_IT?}/bash_it.sh" -i <<< '_bash-it-flash-term "${#BASH_IT_THEME}" "${BASH_IT_THEME}"; printf "\n"'
	done
}

if [[ -n "${BASH_PREVIEW:-}" ]]; then
	_bash-it-preview "${BASH_PREVIEW}" "$@"
	unset BASH_PREVIEW #Prevent infinite looping
fi
