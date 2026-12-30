---
name: bash-it-change
description: Use when developing a feature, fixing a bug, or reviewing a diff or pull request in Bash-it, including small fixes and changes to completions, plugins, aliases, libs, themes or tests.
---

# Changing or reviewing Bash-it

Bash-it runs inside users' interactive shells, from Bash 3.2 up. A mistake breaks their shell or their
completions, often only for some combination of components, so it tends to surface after the merge.

The rules are in [`docs/contributing.rst`](../../../docs/contributing.rst). Read it first. In short: one
feature or fix per PR, tests for every code change, a regression test for every bug fix, tabs, `command`
before external commands, `dash-separated` function names, new files in `clean_files.txt`, no force-push
to an open PR.

## While writing

**Tests.** Write the test first and watch it fail on the unfixed code. A test that has never failed
proves nothing.

**Bash 3.2.** Run the code on 3.2; reading it is not enough. Known traps:

| Trap on 3.2 | Instead |
|---|---|
| `declare -A`, `mapfile`, `local -n`, `${x,,}`, `${x@Q}` do not exist | indexed arrays, `read` loops, `tr`, `printf %q` |
| `"${empty[@]}"` fails under `set -u` | `${a[@]+"${a[@]}"}` |
| `VAR=x command cmd` loses `VAR` with a `DEBUG` trap and `functrace` (bats sets both) | `command env VAR=x cmd` |
| `complete -p` prints the `-C` command unquoted; 5.x quotes it | handle both forms |
| Under `set -e`, a failing `if command grep …` exits the shell. Upstream 3.2 only, not Apple's, so a macOS run does not show it; `install.sh` uses `set -e` | `\grep` in that condition (still skips aliases) |

The macOS and container runs are different builds of 3.2. Neither replaces the other. As of December 2026, five `test/install` tests fail in the container on master for the reason in the last row.

If a feature really needs Bash 4+, disable it cleanly with a logged reason, as
`plugins/available/pack.plugin.bash` does, and say so in the docs and the PR.

**Idempotent.** `bash-it reload` sources everything again. Loading twice must give the same state as
loading once: no errors, no duplicated `PATH` or `PROMPT_COMMAND` entries, no wrapper around a wrapper,
and redefined things picked up. Test it by loading twice and comparing.

**Code that parses shell output or generates code** (`complete -p`, `alias -p`, `eval`, `source` of a
generated file): the input is whatever any user or tool registered, and one bad line can break everything
generated after it. Test values with spaces, quotes, `;`, `|`, `$( )`, and text that looks like the syntax
you search for (an option name inside a quoted argument). Assert that stderr is empty.
`test/completion/aliases.completion.bats` has an example.

## Verify

Commit first: `test/run` tests `HEAD`, not your uncommitted changes.

```bash
git fetch origin

# hooks: prek, or pre-commit if prek is missing
"$(command -v prek || command -v pre-commit)" run --from-ref origin/master --to-ref HEAD

# the hooks skip *.bats, CI's ShellCheck does not
git diff --name-only --diff-filter=d origin/master...HEAD -- '*.bash' '*.sh' '*.bats' | xargs shellcheck

test/run

# Bash 3.2 on macOS
PATH="/bin:/usr/bin:$PATH" test/run

# Bash 3.2 elsewhere: run in a container, on a throwaway clone
tmp=$(mktemp -d) && git clone -q . "$tmp" && docker run --rm -v "$tmp":/repo -w /repo -e TEST_JOBS=1 \
	docker.io/library/bash:3.2 bash -c 'apk add -q --no-cache git curl perl coreutils procps util-linux grep sed findutils \
	&& git config --global --add safe.directory "*" && test/run'
```

A failure counts as "pre-existing" only after you have seen it on a freshly fetched `origin/master`.
A stale local `master` can also make a regression test pass when it should fail.

## Reviewing a diff

Green CI and the author's tests cover the inputs the author thought of. Before approving:

1. For each new or widened condition, list which inputs **newly** reach that branch, and run one that the
   author did not intend. Compare with the base.
2. Run hostile input through any parser or generator the diff touches (see above).
3. Check every claim in comments and the PR text about shell behaviour on 3.2 and on 5.x.
4. Load twice.
5. Ask what happens when the new code is absent a test: removed lines and untested branches.

Report what you ran and what you only read. "Unreachable" and "no new input" are claims: show the run.

## Before calling it done

`gh pr checks <number>` all finished and green, and bot and reviewer comments read
(`gh api repos/Bash-it/bash-it/pulls/<number>/comments`). Pending is not green.
