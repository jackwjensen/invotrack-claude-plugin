#!/usr/bin/env bash
# InvoTrack's two hooks: `invotrack.sh session-start` and `invotrack.sh prompt`.
#
# Claude Code passes the hook input as JSON on stdin and the plugin's settings as
# CLAUDE_PLUGIN_OPTION_BASE_URL and CLAUDE_PLUGIN_OPTION_DEVICE_TOKEN. Only the session id
# leaves the PC, and for a prompt the name of the tag it starts with — never the prompt, the
# working folder or the transcript path (README, "Kun metadata forlader din computer").
#
# What the script guards against:
# - The device token is never a command-line argument: curl reads the Authorization header
#   from stdin, and printf is a shell builtin, so the token never shows in a process list.
# - The token goes only to an https address; plain http only to this machine, for development.
# - Claude Code adds a hook's stdout to Claude's context. Only an answer shaped like
#   InvoTrack's own (a hook response for this event, or "{}") is passed on; anything else —
#   an error page, a proxy's text — is dropped.
# - Values read from the hook input are checked against a strict pattern before they go into
#   the JSON body, so nothing from the input can break out of its string.
set -u

event="${1:-}"
case "$event" in
  session-start) hook_event="SessionStart"; max_seconds=8 ;;
  prompt) hook_event="UserPromptSubmit"; max_seconds=4 ;;
  *) echo "InvoTrack: unknown hook '$event'." >&2; exit 1 ;;
esac

base_url="${CLAUDE_PLUGIN_OPTION_BASE_URL:-}"
base_url="${base_url%/}"
case "$base_url" in
  https://?*) ;;
  http://localhost | http://localhost:* | http://localhost/* \
  | http://127.0.0.1 | http://127.0.0.1:* | http://127.0.0.1/* \
  | "http://[::1]" | "http://[::1]:"* | "http://[::1]/"*) ;;
  *)
    echo "InvoTrack: the InvoTrack address must start with https:// - nothing was sent." >&2
    exit 1
    ;;
esac

input=$(cat)

# The hook input's "session_id". A quote inside the prompt reaches us escaped (\"), so a
# "session_id" typed in a prompt never matches.
session_id=$(printf '%s' "$input" | sed -n -E 's/.*"session_id"[[:space:]]*:[[:space:]]*"([^"]*)".*/\1/p' | head -n 1)
if ! printf '%s' "$session_id" | grep -Eq '^[A-Za-z0-9_-]{1,128}$'; then
  echo "InvoTrack: no usable session id in the hook input - nothing was sent." >&2
  exit 0
fi

if [ "$event" = "prompt" ]; then
  # The prompt's leading tag (`<task-notification>`, `<command-name attr=`), so InvoTrack can tell
  # Claude Code's own messages from typed ones. Only a whole opening tag counts; the name is at
  # most 64 letters, digits, _ or -, so it can go into the JSON body as it is.
  lead=$(printf '%s' "$input" | sed -n -E 's/.*"prompt"[[:space:]]*:[[:space:]]*"[[:space:]]*<([A-Za-z0-9_-]{1,64})(>| [A-Za-z_:-]{1,64}=).*/\1/p' | head -n 1)
  body="{\"session_id\":\"$session_id\",\"lead\":\"$lead\"}"
  path="/api/activity/prompt"
else
  body="{\"session_id\":\"$session_id\"}"
  path="/api/activity/session-start"
fi

token="${CLAUDE_PLUGIN_OPTION_DEVICE_TOKEN:-}"
if ! answer=$(printf 'Authorization: Bearer %s\n' "$token" \
  | curl -s -f -m "$max_seconds" --proto =http,https -X POST -H @- -H "Content-Type: application/json" \
      --data "$body" "$base_url$path"); then
  if [ "$event" = "session-start" ]; then
    echo "InvoTrack: could not reach $base_url - this session is not registered in InvoTrack." >&2
    exit 1
  fi
  exit 0
fi

case "$answer" in
  "{}" | "") ;;
  "{\"hookSpecificOutput\":{\"hookEventName\":\"$hook_event\","*) printf '%s\n' "$answer" ;;
  *) echo "InvoTrack: unexpected answer from $base_url - ignored." >&2 ;;
esac
exit 0
