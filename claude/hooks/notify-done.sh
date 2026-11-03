#!/usr/bin/env bash
t=$(jq -r '.transcript_path')
[ -f "$t" ] || exit 0
start=$(jq -r 'select(.type=="user" and (.message.content|type)=="string" and (.isMeta|not)) | .timestamp' "$t" | tail -1)
[ -n "$start" ] || exit 0
elapsed=$(( $(date +%s) - $(date -d "$start" +%s) ))
[ "$elapsed" -gt 120 ] || exit 0
notify-send -i /usr/share/icons/Colloid-Light/apps/scalable/claude.svg "Claude Code" "Done in $((elapsed / 60))m $((elapsed % 60))s ($(basename "$(jq -r '.cwd' <<<"$(tail -1 "$t")")"))"
