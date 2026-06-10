#\!/bin/bash
# Attack-wave digest -> Slack (managed by ansible: edge-security)
WEBHOOK=$(cat /etc/fail2ban/slack_webhook 2>/dev/null)
case "$WEBHOOK" in https://hooks.slack.com/*) ;; *) exit 0 ;; esac
HOST=$(hostname); ST=/run/attack-watch; mkdir -p "$ST"
cur_b=$(grep -c "] Ban " /var/log/fail2ban.log 2>/dev/null || echo 0)
prev_b=$(cat "$ST/bans" 2>/dev/null || echo 0); echo "$cur_b" > "$ST/bans"
[ "$cur_b" -lt "$prev_b" ] && prev_b=0; d_b=$((cur_b - prev_b))
cur_d=$(nft list chain inet firewalld filter_IN_public_deny 2>/dev/null | grep -oE 'packets [0-9]+' | awk '{s+=$2} END{print s+0}'); cur_d=${cur_d:-0}
prev_d=$(cat "$ST/drops" 2>/dev/null || echo 0); echo "$cur_d" > "$ST/drops"
[ "$cur_d" -lt "$prev_d" ] && prev_d=0; d_d=$((cur_d - prev_d))
if [ "$d_b" -ge 20 ]; then
  if [ -f "$ST/lastalert" ] && [ $(( $(date +%s) - $(stat -c %Y "$ST/lastalert") )) -lt 1800 ]; then exit 0; fi
  date +%s > "$ST/lastalert"
  TOP=$(grep "] Ban " /var/log/fail2ban.log | tail -80 | grep -oE 'Ban [0-9.]+' | awk '{print $2}' | sort | uniq -c | sort -rn | head -5 | awk '{printf "%s(%s) ",$2,$1}')
  TEXT=":rotating_light: *Attack wave* host=\`$HOST\` | last ~5m bans=$d_b | top: $TOP"
  curl -s -m 10 -X POST -H 'Content-type: application/json' --data "{\"text\":\"$TEXT\"}" "$WEBHOOK" >/dev/null 2>&1 || true
fi
