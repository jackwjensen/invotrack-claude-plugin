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
# - Claude Code adds a hook's stdout to Claude's context. Only a one-line answer that begins and
#   ends like InvoTrack's own (a hook response for this event, or "{}") is passed on; an error
#   page or a proxy's text is dropped. The answer is not parsed, so this does not guard against
#   the InvoTrack server itself.
# - Values read from the hook input are checked against a strict pattern before they go into
#   the JSON body, so nothing from the input can break out of its string.
set -u

event="${1:-}"
case "$event" in
  session-start) hook_event="SessionStart"; max_seconds=8 ;;
  prompt) hook_event="UserPromptSubmit"; max_seconds=4 ;;
  *) echo "InvoTrack: unknown hook '$event'." >&2; exit 1 ;;
esac

# A failure the user must hear about: at session start the session goes unregistered, so the hook
# fails (Claude Code shows the user a failed hook's stderr). On a prompt it stays quiet — the start
# hook has already said so, and a message on every prompt would only be noise.
give_up() {
  echo "InvoTrack: $1" >&2
  if [ "$event" = "session-start" ]; then exit 1; fi
  exit 0
}

base_url="${CLAUDE_PLUGIN_OPTION_BASE_URL:-}"
base_url="${base_url%/}"
# No "@" anywhere: curl reads what comes before it as a user name, so http://localhost:x@other.host
# would send the token in clear to other.host. A port is digits only.
case "$base_url" in
  *@*) give_up "the InvoTrack address may not contain @ - nothing was sent." ;;
esac
local_host_port='http://(localhost|127\.0\.0\.1|\[::1\])(:[0-9]{1,5})?(/.*)?$'
case "$base_url" in
  https://?*) ;;
  *)
    if ! printf '%s' "$base_url" | grep -Eq "^$local_host_port"; then
      give_up "the InvoTrack address must start with https:// (plain http only to this computer) - nothing was sent."
    fi
    ;;
esac

input=$(cat)

# The hook input's "session_id". A quote inside the prompt reaches us escaped (\"), so a
# "session_id" typed in a prompt never matches.
session_id=$(printf '%s' "$input" | sed -n -E 's/.*"session_id"[[:space:]]*:[[:space:]]*"([^"]*)".*/\1/p' | head -n 1)
if ! printf '%s' "$session_id" | grep -Eq '^[A-Za-z0-9_-]{1,128}$'; then
  give_up "no usable session id in the hook input - nothing was sent, and this session is not registered."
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
  give_up "could not reach $base_url, or it refused the device key - this session is not registered in InvoTrack."
fi

# One line that begins and ends like InvoTrack's own hook response for this event. This keeps an
# error page or a proxy's text out of Claude's context; it does not parse the JSON, so it is no
# defence against InvoTrack itself answering something else.
newline='
'
case "$answer" in
  "{}" | "") ;;
  *"$newline"*) give_up "unexpected answer from $base_url - ignored, and this session may not be registered." ;;
  "{\"hookSpecificOutput\":{\"hookEventName\":\"$hook_event\","*'"}}') printf '%s\n' "$answer" ;;
  *) give_up "unexpected answer from $base_url - ignored, and this session may not be registered." ;;
esac
exit 0
