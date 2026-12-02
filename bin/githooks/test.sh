#!/bin/bash
# bin/githooks/test.sh — the pre-push guard's own tests. Everything happens in a temporary folder: a
# throwaway HOME (so the private list is the test's own, never yours), a bare remote, and a clone with the
# guard installed by bin/install-githooks; then one push per case, each judged by the guard's exit and
# what it printed. The secret values are made up at run time, so nothing in this file matches anything.
# Needs git, python3 and gitleaks. Prints one line per case; exits 1 if any case fails.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
TMP="$(mktemp -d -t ambient-guard-test)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home"
export GIT_CONFIG_NOSYSTEM=1
# The ssh ones too: an exported GIT_SSH_COMMAND, GIT_SSH or GIT_SSH_VARIANT beats the config the unaskable-
# remote case sets (git's own order), so a shell that picks its key that way would fail that case falsely.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT AMBIENT_GUARD_TEST_NO_GITLEAKS \
  GIT_SSH_COMMAND GIT_SSH GIT_SSH_VARIANT
mkdir -p "$HOME/.variorum"
LIST="$HOME/.variorum/private-tokens.txt"

pass=0; fail=0
ok() { pass=$((pass + 1)); echo "ok    $1"; }
no() { fail=$((fail + 1)); echo "FAIL  $1"; [ -z "${2:-}" ] || printf '%s\n' "$2" | sed 's/^/      /'; }

OUT=""; RC=0
push() { OUT="$(git push "$@" 2>&1)"; RC=$?; }
refused() { # $1 = the case, $2 = text the refusal must hold
  if [ "$RC" -ne 0 ] && grep -q 'pre-push guard: REFUSED' <<<"$OUT" && grep -qF -- "$2" <<<"$OUT"; then ok "$1"; else no "$1" "$OUT"; fi
}
clean() { # $1 = the case, $2 = text the clean line must hold (optional)
  if [ "$RC" -eq 0 ] && grep -q 'pre-push guard: clean' <<<"$OUT" && grep -qF -- "${2:-clean}" <<<"$OUT"; then ok "$1"; else no "$1" "$OUT"; fi
}
unseen() { # $1 = the case, $2 = a value that must never be printed
  if grep -qF -- "$2" <<<"$OUT"; then no "$1: the value was printed" "$OUT"; else ok "$1: the value is never printed"; fi
}
back() { git reset -q --hard origin/main; }  # drop a refused case's commits (local only)

SECRET="tok$RANDOM$RANDOM-private-$(date +%s)"
TOKEN="ghp_$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 36)"
HOMEPATH="/""Users""/devuser/notes.txt"
NOREPLY="1+dev@users.noreply.github.com"

git init -q --bare "$TMP/remote.git"
git clone -q "$TMP/remote.git" "$TMP/work" 2>/dev/null
cd "$TMP/work" || exit 1
git symbolic-ref HEAD refs/heads/main
git config user.name Dev
git config user.email dev@example.com
ln -s "$REPO/bin" bin
printf '/bin\n' >> .git/info/exclude

# --- the installer ---------------------------------------------------------------------------------------
if bin/install-githooks --check >/dev/null 2>&1; then no "check says OFF before installing"; else ok "check says OFF before installing"; fi
INSTALL="$(bin/install-githooks 2>&1)"
if [ "$(git config --local core.hooksPath)" = "$(git rev-parse --path-format=absolute --git-common-dir)/ambient-hooks" ]; then
  ok "install points core.hooksPath at the shim"; else no "install points core.hooksPath at the shim" "$INSTALL"; fi
if grep -q 'gitleaks alone' <<<"$INSTALL"; then ok "install says gitleaks scans alone without a list"; else no "install says gitleaks scans alone without a list" "$INSTALL"; fi
if bin/install-githooks --check >/dev/null 2>&1; then ok "check says ON"; else no "check says ON"; fi

# --- no private list: gitleaks alone ---------------------------------------------------------------------
echo hello > a.txt && git add a.txt && git commit -qm "a clean start"
push -u origin main
clean "a first push to an empty remote" "gitleaks alone"

printf 'token = %s\n' "$TOKEN" > t.txt && git add t.txt && git commit -qm "a token"
push origin main
refused "gitleaks finds a token in an added line" "[gitleaks:"
unseen "gitleaks finds a token in an added line" "$TOKEN"
back

# --- the private list ------------------------------------------------------------------------------------
cat > "$LIST" <<EOF
# the test's own list
secret-word lit:$SECRET
home-path re:(?-i:/Users/)(?!Shared\b|someone\b)[A-Za-z0-9._-]{4,}
public-identity@identity re:<(?![^<>]*@users\.noreply\.github\.com>)(?!noreply@github\.com>)[^<>]*>
keep secret-word allowed/*
EOF
git config user.email "$NOREPLY"

echo "fine" >> a.txt && git commit -qam "a clean change under the noreply address"
push origin main
clean "a clean push with the list" "by gitleaks and the private list"

echo "the value: $SECRET" >> a.txt && git commit -qam "a secret line"
push origin main
refused "a literal in an added line" "[secret-word]"
unseen "a literal in an added line" "$SECRET"
back

mkdir -p allowed && echo "$SECRET" > allowed/x.txt && git add allowed && git commit -qm "a value meant to publish"
push origin main
clean "a keep line lets its class publish under its glob"

echo more >> a.txt && git commit -qam "about $SECRET"
push origin main
refused "a literal in a commit message" "commit message, line 1"
unseen "a literal in a commit message" "$SECRET"
back

echo x > "notes-$SECRET.txt" && git add . && git commit -qm "a named file"
push origin main
refused "a literal in an added file's path" "file path"
unseen "a literal in an added file's path" "$SECRET"
back

git mv a.txt "renamed-$SECRET.txt" && git commit -qm "a rename"
push origin main
refused "a literal in a renamed file's path" "[secret-word]"
back

echo more >> a.txt && git commit -qam "a branch"
push origin "HEAD:refs/heads/b-$SECRET"
refused "a literal in a pushed ref's name" "ref name"
unseen "a literal in a pushed ref's name" "$SECRET"
back

echo "see $HOMEPATH" >> a.txt && git commit -qam "a home path"
push origin main
refused "a regular expression in an added line" "[home-path]"
back

# A host's own ref (a pull request's head, as GitHub keeps them) names a commit this clone lacks; a fetch never
# brings it, so it is no reason to name one.
PULL="$(git -C "$TMP/remote.git" -c user.name=Host -c user.email="$NOREPLY" commit-tree 'main^{tree}' -p main -m "a pull request's head")"
git -C "$TMP/remote.git" update-ref refs/pull/1/head "$PULL"
echo more >> a.txt && git -c user.email=dev@example.com commit -qam "under another address"
push origin main
refused "an identity the list keeps from publishing" "[public-identity]"
if grep -q 'reset-author' <<<"$OUT"; then ok "the identity refusal says how to make the commit again"; else no "the identity refusal says how to make the commit again" "$OUT"; fi
if grep -q 'git fetch' <<<"$OUT"; then no "a commit only a host's pull ref names is no reason to fetch" "$OUT"; else ok "a commit only a host's pull ref names is no reason to fetch"; fi
git commit -q --amend --reset-author --no-edit
push origin main
clean "the same commit made again under the noreply address"

printf '*.dat -diff\n*.txt binary\n' > .gitattributes && echo "$SECRET" > b.dat && echo "$SECRET" > c.txt
git add . && git commit -qm "text files an attribute calls binary"
push origin main
refused "an attribute does not hide a text file" "b.dat:1"
if grep -qF 'c.txt:1' <<<"$OUT"; then ok "nor does the binary attribute"; else no "nor does the binary attribute" "$OUT"; fi
back

printf 'head\0%s\n' "$SECRET" > blob.bin && git add blob.bin && git commit -qm "a true binary"
push origin main
clean "a true binary (a NUL in its first 8000 bytes) is not read"

# history the remote already holds is never judged again: a branch pushed past the guard (the test's own
# fixture), merged in
git checkout -q -b old origin/main && echo "$SECRET" > old.txt && git add old.txt && git commit -qm "old"
git push -q --no-verify origin old 2>/dev/null
git checkout -q main
git merge -q --no-ff --no-edit origin/old
push origin main
clean "a merge brings nothing new against its parents"
git reset -q --hard origin/main
git merge -q --no-ff --no-commit origin/old && echo "$SECRET" >> a.txt && git add a.txt && git commit -qm "a merge with a line of its own"
push origin main
refused "a line new against every parent of a merge" "a.txt:"
back

git tag -a v1 -m "release $SECRET"
push origin v1
refused "a literal in an annotated tag's message" "tag message, line 1"
git tag -d v1 >/dev/null

push origin :old
if [ "$RC" -eq 0 ]; then ok "a deletion publishes nothing"; else no "a deletion publishes nothing" "$OUT"; fi

printf '!starter\n' >> "$LIST"
echo again >> a.txt && git commit -qam "with a starter list"
push origin main
clean "a starter list says so" "still the starter"
sed -i '' '/^!starter$/d' "$LIST"

printf 'bad-entry %s\n' "$SECRET" >> "$LIST"
echo again >> a.txt && git commit -qam "with a malformed list"
push origin main
refused "a malformed list refuses" "malformed entry at line"
unseen "a malformed list refuses" "$SECRET"
sed -i '' '$d' "$LIST"

AMBIENT_GUARD_TEST_NO_GITLEAKS=1 push origin main
refused "no gitleaks refuses" "gitleaks is not installed"

rm bin
push origin main
refused "a clone with no guard checked out refuses" "the guard is missing"
ln -s "$REPO/bin" bin

git config --local --unset core.hooksPath
if bin/install-githooks --check >/dev/null 2>&1; then no "check says OFF once unset"; else ok "check says OFF once unset"; fi
bin/install-githooks >/dev/null 2>&1
push origin main
clean "installed again, the push goes"

# --- what the remote holds is asked of the remote at push time, never read off remote-tracking refs --------
# Round 1's BLOCKER, in the flip's own shape: origin repointed at a new, empty repository while the clone's
# tracking refs still name the old remote's history, which the new one does not hold. Here that history
# carries "a clean start", made under dev@example.com before the list existed.
git init -q --bare "$TMP/new.git"
git remote set-url origin "$TMP/new.git"
git checkout -q -b fresh main && echo fresh >> a.txt && git commit -qam "new work over the old history"
push origin fresh
refused "a repointed origin: its stale tracking refs excuse nothing" "[public-identity]"
if git -C "$TMP/new.git" rev-parse -q --verify refs/heads/fresh >/dev/null; then
  no "the new remote received nothing" "$(git -C "$TMP/new.git" log --format='%h %ae %s' fresh)"; else ok "the new remote received nothing"; fi
git checkout -q main && git branch -q -D fresh
git remote set-url origin "$TMP/remote.git"

# A remote may hold commits this clone has never seen (another clone's branch): they are left out of the
# question, and the push goes.
git clone -q "$TMP/remote.git" "$TMP/other" 2>/dev/null
git -C "$TMP/other" -c user.name=Other -c user.email="$NOREPLY" commit -q --allow-empty -m "made elsewhere"
git -C "$TMP/other" push -q --no-verify origin HEAD:refs/heads/elsewhere 2>/dev/null
echo seen >> a.txt && git commit -qam "a push beside a commit this clone has never seen"
push origin main
clean "a commit the remote holds and this clone lacks is left out" "1 commit"

# The remote cannot be asked: the guard refuses rather than guess. A stand-in for ssh lets git's own push in
# but answers no ask while $TMP/no-ask exists; the clone's tracking refs for it are current.
cat > "$TMP/fake-ssh" <<'FAKE'
#!/bin/sh
# a stand-in for ssh: runs the git command it is handed on this machine; no upload-pack while no-ask exists
shift
case "$*" in
  git-upload-pack*) if [ -e "$(dirname "$0")/no-ask" ]; then echo "the stand-in host gives no answer" >&2; exit 1; fi ;;
esac
exec sh -c "git ${*#git-}"
FAKE
chmod +x "$TMP/fake-ssh"
git config core.sshCommand "$TMP/fake-ssh" && git config ssh.variant simple
git remote add far "fakehost:$TMP/remote.git" && git fetch -q far
touch "$TMP/no-ask"
echo far >> a.txt && git commit -qam "a push the remote cannot be asked about"
push far main
refused "a remote that cannot be asked refuses the push" "could not ask the remote what it already holds"
rm -f "$TMP/no-ask"
git remote remove far && git config --unset core.sshCommand && git config --unset ssh.variant
git fetch -q origin && back  # (a guard that let that push through moved the remote's main: catch up first)

# Round 1's MINOR: the remote's address written through a url.<base>.insteadOf alias, and a NEW branch
# pushed through it (no old sha on the push's line to stand in). The guard asks the address git pushes to,
# so history the remote holds is still known and only the new commit is judged (the old URL comparison
# never matched an alias, judged the whole history again, and refused that branch for good).
git config "url.$TMP/.insteadOf" alias:
git remote set-url origin alias:remote.git
git checkout -q -b aliased main && echo alias >> a.txt && git commit -qam "a new branch through an alias"
push origin aliased
clean "an insteadOf alias: history the remote holds is not judged again" "1 commit"
git checkout -q main
git remote set-url origin "$TMP/remote.git" && git config --unset "url.$TMP/.insteadOf"

# Round 2's MINOR: a clone BEHIND its remote (another clone pushed onto main — or a pull request merged on the
# host) pushes a NEW branch. The remote's main now names a commit this clone has not fetched, so the history
# under it is left out by nothing and is judged again here ("a clean start", made under dev@example.com, among
# it). The guard cannot tell that apart without the commit, so it refuses, and the remedy it names must be the
# fetch — not remaking commits the remote already holds. Fetched, the same push is clean: one commit.
git push -q origin --delete aliased elsewhere 2>/dev/null  # (no other branch may reach main's history)
git -C "$TMP/other" fetch -q origin && git -C "$TMP/other" reset -q --hard origin/main
git -C "$TMP/other" -c user.name=Other -c user.email="$NOREPLY" commit -q --allow-empty -m "pushed from another clone"
git -C "$TMP/other" push -q origin HEAD:main 2>/dev/null
git checkout -q -b behind main && echo behind >> a.txt && git commit -qam "a new branch from a clone behind its remote"
push origin behind
refused "a clone behind its remote: the refusal names the fetch" "git fetch origin"
if grep -qF 'If the push still refuses once this clone has fetched' <<<"$OUT"; then
  ok "a clone behind its remote: remaking commits is advised only after the fetch"
else no "a clone behind its remote: remaking commits is advised only after the fetch" "$OUT"; fi
git fetch -q origin
push origin behind
clean "a clone behind its remote, once fetched: history the remote holds is left out" "1 commit"
git checkout -q main && back

# Round 2's NIT: a partial clone (--filter=blob:none) asked which advertised commits it has must not fetch the
# ones it lacks — git would fetch each one from its promisor remote, a round trip apiece, inside the hook, and
# write it into the clone. The push still goes; the commit it lacks is still missing afterwards.
git -C "$TMP/remote.git" config uploadpack.allowFilter true
git clone -q --filter=blob:none -b main "file://$TMP/remote.git" "$TMP/partial" 2>/dev/null
git -C "$TMP/other" -c user.name=Other -c user.email="$NOREPLY" commit -q --allow-empty -m "a branch the partial clone lacks"
git -C "$TMP/other" push -q origin HEAD:refs/heads/unseen 2>/dev/null
UNSEEN="$(git -C "$TMP/other" rev-parse HEAD)"
cd "$TMP/partial" || exit 1
git config user.name Dev && git config user.email "$NOREPLY"
ln -s "$REPO/bin" bin && printf '/bin\n' >> .git/info/exclude && bin/install-githooks >/dev/null 2>&1
if [ "$(git config remote.origin.promisor)" = true ] && ! GIT_NO_LAZY_FETCH=1 git cat-file -e "$UNSEEN" 2>/dev/null; then
  ok "a partial clone that lacks a commit the remote's branch names"; else no "a partial clone that lacks a commit the remote's branch names"; fi
echo partial >> a.txt && git commit -qam "a push from a partial clone"
push origin main
clean "a partial clone pushes" "1 commit"
if GIT_NO_LAZY_FETCH=1 git cat-file -e "$UNSEEN" 2>/dev/null; then
  no "a partial clone: asking what the remote holds fetches nothing" "$UNSEEN was fetched into the clone"
else ok "a partial clone: asking what the remote holds fetches nothing"; fi
cd "$TMP/work" || exit 1

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
