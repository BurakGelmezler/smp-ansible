#\!/bin/bash
# fail2ban -> Slack (managed by ansible: edge-security)
JAIL="$1"; IP="$2"; FAILURES="$3"
WEBHOOK=$(cat /etc/fail2ban/slack_webhook 2>/dev/null)
case "$WEBHOOK" in https://hooks.slack.com/*) ;; *) exit 0 ;; esac
HOST=$(hostname)
TEXT=":no_entry: *fail2ban ban* host=\`$HOST\` jail=\`$JAIL\` ip=\`$IP\` failures=$FAILURES"
curl -s -m 10 -X POST -H 'Content-type: application/json' --data "{\"text\":\"$TEXT\"}" "$WEBHOOK" >/dev/null 2>&1 || true
