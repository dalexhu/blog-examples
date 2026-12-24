#!/bin/sh
# PreToolUse hook: reads the tool call as JSON on stdin and refuses commands that would change production.
# It looks at text, so it stops slips. It is not a security boundary: see run.sh, step 2.
cmd=$(jq -r '.tool_input.command // ""')

refuse() {
  jq -n --arg why "$1" '{hookSpecificOutput: {hookEventName: "PreToolUse",
    permissionDecision: "deny", permissionDecisionReason: $why}}'
  exit 0
}

case "$cmd" in
  *prod-*) ;;
  *) exit 0 ;;                      # not about production: the normal rules decide
esac
if printf '%s' "$cmd" | grep -qE '\b(restart|stop|reload|rm|mv|tee|kill|reboot|DROP|DELETE|UPDATE|INSERT)\b|>'; then
  refuse "This changes production. Show the change, its effect and the way back, and let a person run it."
fi
exit 0
