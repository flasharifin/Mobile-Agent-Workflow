#!/usr/bin/env bash
# Usage: jira.sh get KEY | comments KEY | transitions KEY | search JQL [max] | comment KEY FILE|- | transition KEY ID | attach KEY FILE...
# Jira REST with an API token: fallback for when the Atlassian MCP is rate-limited (429).
# Site + email: env JIRA_SITE / JIRA_EMAIL, else ${AGENT_WORKFLOW_STATE:-~/.agent-workflow}/jira.env (same keys).
# Token: env JIRA_TOKEN, else macOS Keychain `-s jira-api-token -a $JIRA_EMAIL`; sent to curl on stdin, never argv.
# Guard checks `transition` ids against jira-transitions.json and blocks writes in audit mode.
# Exit: 0 ok, 1 HTTP error, 2 usage/config, 3 rate-limited (429).
set -u
usage() { sed -n '2p' "$0" >&2; exit 2; }
cfg=${AGENT_WORKFLOW_STATE:-$HOME/.agent-workflow}/jira.env
[ -f "$cfg" ] && { : "${JIRA_SITE:=$(sed -n 's/^JIRA_SITE=//p' "$cfg")}"; : "${JIRA_EMAIL:=$(sed -n 's/^JIRA_EMAIL=//p' "$cfg")}"; }
[ -n "${JIRA_SITE:-}" ] && [ -n "${JIRA_EMAIL:-}" ] || { echo "JIRA_SITE/JIRA_EMAIL kosong: isi $cfg" >&2; exit 2; }
[ -n "${JIRA_TOKEN:-}" ] || JIRA_TOKEN=$(security find-generic-password -s jira-api-token -a "$JIRA_EMAIL" -w 2>/dev/null) ||
  { echo "token tidak ada di Keychain (jira-api-token / $JIRA_EMAIL)" >&2; exit 2; }

body=$(mktemp); trap 'rm -f "$body"' EXIT
req() { # method path [json] [extra curl args...]
  local code
  code=$(printf 'user = "%s:%s"\n' "$JIRA_EMAIL" "$JIRA_TOKEN" |
    curl -s -K - -X "$1" -H 'Accept: application/json' ${3:+-H 'Content-Type: application/json' --data "$3"} "${@:4}" \
      -o "$body" -w '%{http_code}' "https://$JIRA_SITE$2")
  case $code in
    2??) return 0;;
    429) echo "Jira 429 (rate limit): coba lagi nanti" >&2; exit 3;;
    *) echo "Jira HTTP $code: $(head -c 300 "$body")" >&2; exit 1;;
  esac
}
enc() { jq -rn --arg s "$1" '$s|@uri'; }

cmd=${1:-}; key=${2:-}
case $cmd in
  get) [ -n "$key" ] || usage
    req GET "/rest/api/2/issue/$key?fields=summary,status,issuetype,assignee,reporter,description,issuelinks,updated"
    jq '{key, summary:.fields.summary, status:.fields.status.name, type:.fields.issuetype.name,
         assignee:.fields.assignee.displayName, reporter:.fields.reporter.displayName, updated:.fields.updated,
         links:[.fields.issuelinks[]? | (.outwardIssue // .inwardIssue) | {key, summary:.fields.summary, status:.fields.status.name}],
         description:.fields.description}' "$body";;
  comments) [ -n "$key" ] || usage
    req GET "/rest/api/2/issue/$key/comment?orderBy=created&maxResults=100"
    jq '[.comments[] | {id, author:.author.displayName, created, body}]' "$body";;
  transitions) [ -n "$key" ] || usage
    req GET "/rest/api/2/issue/$key/transitions"
    jq '[.transitions[] | {id, name, to:.to.name}]' "$body";;
  search) [ -n "$key" ] || usage
    req GET "/rest/api/3/search/jql?jql=$(enc "$key")&maxResults=${3:-50}&fields=summary,status,assignee,updated"
    jq '[.issues[] | {key, summary:.fields.summary, status:.fields.status.name, assignee:.fields.assignee.displayName, updated:.fields.updated}]' "$body";;
  comment) [ -n "$key" ] && [ -n "${3:-}" ] || usage
    # v2 takes plain text (wiki markup) instead of v3's ADF; URLs are auto-linked
    req POST "/rest/api/2/issue/$key/comment" "$(jq -Rs '{body:.}' < "${3/#-//dev/stdin}")"
    jq '{id, created}' "$body";;
  transition) [ -n "$key" ] && [ -n "${3:-}" ] || usage
    req POST "/rest/api/2/issue/$key/transitions" "$(jq -cn --arg i "$3" '{transition:{id:$i}}')"
    echo "{\"key\":\"$key\",\"transition\":\"$3\"}";;
  attach) [ -n "$key" ] && [ -n "${3:-}" ] || usage
    # comment text then embeds each file by name: !TC1-01.png|thumbnail!
    files=(); for f in "${@:3}"; do [ -f "$f" ] || { echo "file tidak ada: $f" >&2; exit 2; }; files+=(-F "file=@$f"); done
    req POST "/rest/api/2/issue/$key/attachments" "" -H 'X-Atlassian-Token: no-check' "${files[@]}"
    jq '[.[] | {id, filename, size}]' "$body";;
  *) usage;;
esac
