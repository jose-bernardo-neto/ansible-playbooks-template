#!/usr/bin/env bash
# Testa um playbook num container descartável: executa, repete para confirmar a
# idempotência (changed=0) e verifica o resultado.
#
# tests/run-container.sh <debian:13|ubuntu:24.04> <cenário>
# tests/run-container.sh --list
set -euo pipefail
cd "$(dirname "$0")/.."

# O Dokploy precisa de Podman com root (Docker dentro do container):
# sudo --preserve-env=PATH,HOME tests/run-container.sh ubuntu:24.04 dokploy
paas_scenarios="dokploy"
scenarios="bootstrap update ssh fail2ban auto-updates lynis caddy nginx redis node-exporter postgresql restic"
[[ "${1:-}" == --list ]] && { tr ' ' '\n' <<< "$scenarios $paas_scenarios"; exit 0; }

base=$1 scenario=$2
image="ansible-templates-test:${base//:/-}"
name="att-${base//[:.]/-}-$scenario"
work=$(mktemp -d)
trap 'podman rm -f -v "$name" >/dev/null 2>&1 || true; rm -rf "$work"' EXIT
secret=$(head -c 18 /dev/urandom | base64 | tr '+/' 'ab')

playbooks=() vars='{}' verify=true run_args=()
# Docker dentro do container: precisa de privilégios e de um volume próprio
if [[ " $paas_scenarios " == *" $scenario "* ]]; then
  run_args=(--privileged --volume /var/lib/docker)
fi
case $scenario in
  bootstrap)
    playbooks=(essentials/server-bootstrap)
    vars='{"server_bootstrap_timezone":"Africa/Luanda","server_bootstrap_admin_ssh_keys":["ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA ci"]}'
    verify='sudo -u deploy sudo -n true && date +%Z | grep -q WAT' ;;
  update)
    playbooks=(essentials/system-update) ;;
  ssh)
    playbooks=(hardening-security/ssh-hardening)
    verify='systemctl start ssh && sshd -T | grep -qx "permitrootlogin no" && ssh-keyscan -T 5 127.0.0.1 2>/dev/null | grep -q ssh-ed25519' ;;
  fail2ban)
    playbooks=(hardening-security/fail2ban)
    verify='sleep 2; fail2ban-client status sshd' ;;
  auto-updates)
    playbooks=(hardening-security/auto-updates)
    verify='unattended-upgrade --dry-run' ;;
  lynis)
    playbooks=(hardening-security/lynis-audit)
    vars="{\"lynis_audit_report_dir\":\"$work\"}" ;;
  caddy)
    playbooks=(web/caddy)
    vars='{"caddy_sites":[{"address":"http://app.test","upstream":"127.0.0.1:9000"}]}'
    verify='mkdir -p /srv/t && echo upstream-ok > /srv/t/index.html && (cd /srv/t && python3 -m http.server 9000 >/dev/null 2>&1 &) ; sleep 1; curl -fsS -H "Host: app.test" http://127.0.0.1 | grep -q upstream-ok' ;;
  nginx)
    playbooks=(web/nginx-proxy)
    vars='{"nginx_proxy_sites":[{"domain":"app.test","upstream":"http://127.0.0.1:9000"}]}'
    verify='mkdir -p /srv/t && echo upstream-ok > /srv/t/index.html && (cd /srv/t && python3 -m http.server 9000 >/dev/null 2>&1 &) ; sleep 1; curl -fsS -H "Host: app.test" http://127.0.0.1 | grep -q upstream-ok' ;;
  redis)
    playbooks=(databases/redis)
    vars="{\"redis_password\":\"$secret\"}"
    verify='redis-cli ping 2>&1 | grep -q NOAUTH' ;;
  node-exporter)
    playbooks=(monitoring/node-exporter)
    verify='sleep 1; curl -fsS http://127.0.0.1:9100/metrics | grep -q ^node_uname_info' ;;
  postgresql)
    playbooks=(databases/postgresql backup/postgres-backup)
    vars="{\"postgresql_users\":[{\"name\":\"app\",\"password\":\"$secret\"}],\"postgresql_databases\":[{\"name\":\"app\",\"owner\":\"app\"}]}"
    verify="PGPASSWORD='$secret' psql -h 127.0.0.1 -U app -d app -c 'create table t as select 42 as n' &&
      systemctl start postgres-backup.service &&
      sudo -u postgres createdb restore &&
      sudo -u postgres sh -c 'pg_restore -d restore /var/backups/postgresql/app-*.dump' &&
      sudo -u postgres psql -d restore -Atc 'select n from t' | grep -qx 42" ;;
  restic)
    playbooks=(backup/restic-backup)
    vars="{\"restic_backup_repository\":\"/var/restic-repo\",\"restic_backup_password\":\"$secret\"}"
    verify='systemctl start restic-backup.service && restic-backup-env restic restore latest --target /tmp/r && cmp /etc/passwd /tmp/r/etc/passwd' ;;
  dokploy)
    playbooks=(paas/dokploy)
    verify='docker service ls | grep -q dokploy' ;;
  *) echo "Cenário desconhecido: $scenario" >&2; exit 2 ;;
esac
echo "$vars" > "$work/vars.json"

podman image exists "$image" ||
  podman build -q -t "$image" --build-arg "BASE=docker.io/library/$base" -f tests/Containerfile tests
podman run -d --name "$name" --systemd=always "${run_args[@]}" "$image" >/dev/null

run() {
  local pb
  for pb in "${playbooks[@]}"; do
    ansible-playbook -i "$name," -c containers.podman.podman -u tester \
      -e target_hosts=all -e "@$work/vars.json" "playbooks/$pb.yml"
  done
}

run
run | tee "$work/second.log"
if grep -E '^att-.*changed=[1-9]' "$work/second.log"; then
  echo "FALHOU: $scenario não é idempotente" >&2
  exit 1
fi
podman exec "$name" bash -c "$verify"
echo "PASSOU: $scenario em $base"
