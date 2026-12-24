#!/usr/bin/env bash
# bin/jira.sh against a stub curl: request shape, token via stdin, 429 handling
source "$(dirname "$0")/lib.sh"
REPO="$(cd "$(dirname "$0")/.." && pwd -P)"
J="$REPO/bin/jira.sh"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin"
cat > "$T/bin/curl" <<'S'
#!/usr/bin/env bash
# record args + stdin config; answer with $STUB_CODE and $STUB_BODY
printf '%s\n' "$@" > "$STUB_DIR/args"; cat > "$STUB_DIR/stdin"
out=''; while [ $# -gt 0 ]; do case $1 in -o) out=$2; shift;; esac; shift; done
printf "%s" "${STUB_BODY:-"{}"}" > "$out"; printf '%s' "${STUB_CODE:-200}"
S
chmod +x "$T/bin/curl"
export STUB_DIR=$T PATH="$T/bin:$PATH" JIRA_SITE=acme.atlassian.net JIRA_EMAIL=me@x JIRA_TOKEN=tok

STUB_BODY='{"key":"PROJ-5","fields":{"summary":"S","status":{"name":"To Do"}}}' "$J" get PROJ-5 > "$T/o"; assert_eq 0 $? "get exit 0"
grep -q 'https://acme.atlassian.net/rest/api/2/issue/PROJ-5' "$T/args"; assert_eq 0 $? "get url v2"
grep -q 'me@x:tok' "$T/stdin"; assert_eq 0 $? "token via stdin"
grep -q 'tok' "$T/args"; assert_eq 1 $? "token not in argv"
assert_eq "To Do" "$(jq -r .status "$T/o")" "get prints status"

"$J" transition PROJ-5 21 >/dev/null; assert_eq 0 $? "transition exit 0"
grep -q '/rest/api/2/issue/PROJ-5/transitions' "$T/args"; assert_eq 0 $? "transition url"
grep -q '"id":"21"' "$T/args"; assert_eq 0 $? "transition body"

printf 'Halo Kak\n\nbaris 2' > "$T/c.md"
"$J" comment PROJ-5 "$T/c.md" >/dev/null; assert_eq 0 $? "comment exit 0"
grep -q 'Halo Kak' "$T/args"; assert_eq 0 $? "comment body sent"

"$J" search 'project = PROJ' 5 >/dev/null; grep -q '/rest/api/3/search/jql' "$T/args"; assert_eq 0 $? "search url"

printf 'png' > "$T/a.png"
STUB_BODY='[{"id":"9","filename":"a.png","size":3}]' "$J" attach PROJ-5 "$T/a.png" > "$T/o"; assert_eq 0 $? "attach exit 0"
grep -q '/rest/api/2/issue/PROJ-5/attachments' "$T/args"; assert_eq 0 $? "attach url"
grep -q 'X-Atlassian-Token: no-check' "$T/args"; assert_eq 0 $? "attach xsrf header"
grep -q "file=@$T/a.png" "$T/args"; assert_eq 0 $? "attach sends file"
grep -q 'Content-Type: application/json' "$T/args"; assert_eq 1 $? "attach not json"
assert_eq "a.png" "$(jq -r '.[0].filename' "$T/o")" "attach prints filename"
"$J" attach PROJ-5 "$T/nope.png" >/dev/null 2>&1; assert_eq 2 $? "attach missing file -> 2"

STUB_CODE=429 "$J" get PROJ-5 >/dev/null 2>"$T/e"; assert_eq 3 $? "429 -> exit 3"
grep -q 429 "$T/e"; assert_eq 0 $? "429 message"
STUB_CODE=404 "$J" get PROJ-5 >/dev/null 2>&1; assert_eq 1 $? "404 -> exit 1"
"$J" transition PROJ-5 >/dev/null 2>&1; assert_eq 2 $? "missing arg -> usage"
exit $FAILS
