#!/usr/bin/env bats
# Unit tests for scripts/repo-standard.sh (English first, German second)

load ../helpers

setup() {
  STD="$REPO_ROOT/scripts/repo-standard.sh"
  R="$BATS_TEST_TMPDIR/repo"; mkdir -p "$R"
}

@test "check: an English-only README fails and names what's missing" {
  printf '# Demo\n\nText.\n' > "$R/README.md"
  run "$STD" check "$R"
  [ "$status" -eq 1 ]
  [[ "$output" == *"README.de.md"* ]]
  [[ "$output" == *"Sprachumschalter"* ]]
}

@test "switch: adds the switch right below the first heading, in both files" {
  printf '# Demo\n\nText.\n' > "$R/README.md"
  printf '# Demo\n\nText auf Deutsch.\n' > "$R/README.de.md"
  "$STD" switch "$R"
  [ "$(sed -n 3p "$R/README.md")" = '**English** · [Deutsch](README.de.md)' ]
  [ "$(sed -n 3p "$R/README.de.md")" = '[English](README.md) · **Deutsch**' ]
  run "$STD" check "$R"
  [ "$status" -eq 0 ]
}

@test "switch: running it twice doesn't add a second switch" {
  printf '# Demo\n\nText.\n' > "$R/README.md"
  printf '# Demo\n' > "$R/README.de.md"
  "$STD" switch "$R"; "$STD" switch "$R"
  [ "$(grep -c 'README.de.md)' "$R/README.md")" -eq 1 ]
}

@test "switch: only the first heading gets the switch" {
  printf '# Demo\n\n# Second\n' > "$R/README.md"
  printf '# Demo\n' > "$R/README.de.md"
  "$STD" switch "$R"
  [ "$(grep -c 'README.de.md)' "$R/README.md")" -eq 1 ]
  [ "$(sed -n 3p "$R/README.md")" = '**English** · [Deutsch](README.de.md)' ]
}

@test "this repo follows its own standard" {
  run "$STD" check "$REPO_ROOT"
  [ "$status" -eq 0 ]
}
