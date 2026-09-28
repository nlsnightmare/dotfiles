#!/usr/bin/env bash
export LC_ALL=C
input=$(cat)
cache=~/.cache/claude-rate-limits.json
echo "$input" | jq -c '.rate_limits // empty' > "$cache.tmp" 2>/dev/null &&
  [ -s "$cache.tmp" ] && mv "$cache.tmp" "$cache" || rm -f "$cache.tmp"

IFS=$'\x1f' read -r model cwd ctx h5 h5r d7 cost dur add del < <(echo "$input" | jq -r '
  def r: if . then round else . end;
  [.model.display_name // "Claude", .workspace.current_dir // .cwd,
   (.context_window.used_percentage | r),
   (.rate_limits.five_hour.used_percentage | r), .rate_limits.five_hour.resets_at,
   (.rate_limits.seven_day.used_percentage | r),
   .cost.total_cost_usd, (.cost.total_duration_ms | if . then ./60000 | floor else . end),
   .cost.total_lines_added, .cost.total_lines_removed]
  | map(. // "" | tostring) | join("\u001f")')

R=$'\033[0m' D=$'\033[2m' G=$'\033[32m' Y=$'\033[33m' E=$'\033[31m'
c() { if (($1 >= 90)); then echo -n "$E"; elif (($1 >= 70)); then echo -n "$Y"; else echo -n "$G"; fi; }
s() { out+=" $D|$R $1"; }

out="$D$model$R${cwd:+ ${cwd##*/}}"

if [ -n "$ctx" ]; then
  f=$(( (ctx > 100 ? 100 : ctx) / 10 ))
  printf -v b '%*s' $f ''
  printf -v e '%*s' $((10 - f)) ''
  s "$(c $ctx)[${b// /#}$D${e// /-}$R$(c $ctx)] $ctx%$R"
fi

rl=""
[ -n "$h5" ] && rl="5h $(c $h5)$h5%$R"
[ -n "$h5r" ] && rl+=" $D($(date -d @$h5r +%H:%M))$R"
[ -n "$d7" ] && rl+=" 7d $(c $d7)$d7%$R"
[ -n "$rl" ] && s "${rl# }"

t=""
[ -n "$cost" ] && printf -v t '$%.2f' "$cost"
[ -n "$dur" ] && { ((dur >= 60)) && t+=" $((dur / 60))h$((dur % 60))m" || t+=" ${dur}m"; }
[ -n "$t" ] && s "${t# }"

[ -n "$add$del" ] && s "$G+${add:-0}$R $E-${del:-0}$R"

printf '%s' "$out"
