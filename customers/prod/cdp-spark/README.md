# CDP Spark — prod ansible inventory

Deploys/reconciles the CDP spark systemd units + timers on PRD-Y-SPRK-01
using the role that lives in **smp.datapipelines.spark** `cdp/ansible/`.

## Run (on the spark box itself)
```
# one-time venv lives at /opt/cdp/.ansible-cutover (ansible-core 2.15 + ansible.posix)
cd /opt/cdp/smp.datapipelines.spark/cdp/ansible
sudo ANSIBLE_COLLECTIONS_PATH=/opt/cdp/.ansible-cutover/collections \
  /opt/cdp/.ansible-cutover/venv/bin/ansible-playbook \
  -i /opt/cdp/.ansible-cutover/prod.ini playbook.yml --limit prd-y-sprk-01
# add --check --diff for a dry-run first (ALWAYS on first run after role changes)
```
Copy `prod.ini` from here to `/opt/cdp/.ansible-cutover/prod.ini` if the box copy is lost.

## Key toggles (why they are set)
- `cdp_spark_source_mode=none` — code deploys are done out-of-band (box git can't reach GitHub); role only manages units/timers.
- `cdp_spark_render_env=false` — prod `/etc/cdp-spark/env` is Vault-based (VAULT_ADDR/VAULT_TOKEN + COMMON_PG_DSN), hand-maintained; env.j2 would wipe it.
- `cdp_spark_manage_os=false` — spark user is live; usermod would fail.
- `cdp_spark_enable_overrides=[...18 jobs]` — AUTHORITATIVE enabled set (anything not listed is disabled). cdp-funnel-executor ENABLED 2026-07-17 (RABBIT_URI + FUNNEL_MAX_CONCURRENT in /etc/cdp-spark/env; creds from Vault data_layer/rabbit_default, HAProxy 10.135.9.230:5672 vhost smartmessage).
- `cdp_spark_python=/usr/bin/python3.12` — semantic-category NLP deps (sentence-transformers, lxml) live on 3.12; pymongo jobs still use OS python3.

History: 2026-07-06 full cutover — repo→canonical, 18-job parity with dev, multi-account churn/clv/predictive (all CDP-entitled accounts via CO_ACCOUNTMODULE; COMMON_PG_DSN in the env file).
