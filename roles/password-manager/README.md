# password-manager

Keeps all service passwords in **HashiCorp Vault KV** as the single source of truth.
Replaces the old pattern of storing hard-coded values in `customers/*/group_vars/all/vault.yml`.

## How it works

For every entry in `password_manager_secrets`:

1. **Read** the value from Vault KV (`{{ password_manager_kv_mount }}/data/{{ env }}/{{ key }}`).
2. If the key is **absent**, generate a random 24-char alphanumeric password.
3. If `password_manager_fallback_map` supplies a legacy value (for migration from
   `vault.yml`), prefer that so existing deployments do not rotate their passwords.
4. **Write** the resulting value back to Vault KV.
5. Export it as an Ansible fact named `pm_<key>` so downstream roles can consume it
   without touching Vault themselves.

## Why

- No hard-coded passwords in git.
- Every fresh install auto-generates its own secrets.
- Existing deployments migrate transparently (values flow vault.yml → Vault KV → fact).
- Docs point to `vault kv get …` commands instead of listing actual passwords.

## Usage

```yaml
- name: "Provision passwords"
  hosts: localhost
  connection: local
  gather_facts: false
  vars:
    password_manager_kv_mount: "smp-admin"
    password_manager_vault_addr: "{{ vault_pki_addr }}"
    password_manager_vault_token: "{{ vault_root_token }}"
    password_manager_secrets:
      - { key: "postgresql_admin",    length: 24 }
      - { key: "postgresql_replicator", length: 24 }
      - { key: "redis_default",       length: 24 }
      - { key: "rabbitmq_admin",      length: 24 }
    # Legacy fallback: keeps existing Zurich passwords during migration.
    password_manager_fallback_map:
      postgresql_admin: "{{ vault_postgresql_admin_password | default('') }}"
      postgresql_replicator: "{{ vault_postgresql_replication_password | default('') }}"
      redis_default: "{{ vault_redis_password | default('') }}"
      rabbitmq_admin: "{{ vault_rabbitmq_admin_password | default('') }}"
  roles:
    - role: password-manager

- name: "Configure Redis"
  hosts: redis
  vars:
    redis_password: "{{ hostvars['localhost'].pm_redis_default }}"
  roles:
    - role: redis
```

## Reading outside of Ansible

```
vault kv get -field=password smp-admin/prod/redis_default
```
