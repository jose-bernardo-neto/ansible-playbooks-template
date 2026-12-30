#!/usr/bin/env bash
# Testa, NA PRÓPRIA MÁQUINA, os playbooks que precisam de um kernel real
# (Docker, firewall, sysctl, Dokku, Coolify, K3s). Só para VMs descartáveis, como as do
# GitHub Actions: altera firewall, kernel e pacotes.
#
# CI=true tests/run-vm.sh <cenário>
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "${CI:-}" == true ]] || { echo "Recusado: corre apenas numa VM descartável, com CI=true." >&2; exit 2; }

scenario=$1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
secret=$(head -c 18 /dev/urandom | base64 | tr '+/' 'ab')

playbooks=() vars='{}' verify=true must_log=''
case $scenario in
  system)
    playbooks=(essentials/swap-file hardening-security/kernel-sysctl hardening-security/auditd hardening-security/firewall-ufw)
    vars='{"swap_file_path":"/swap-teste","swap_file_size_mb":256}'
    verify='swapon --show=NAME | grep -qx /swap-teste && auditctl -l | grep -q identity && ufw status | grep -q "Status: active" && test "$(sysctl -n kernel.kptr_restrict)" = 2' ;;
  docker)
    playbooks=(docker/docker-install docker/docker-hardening docker/docker-firewall docker/docker-cleanup docker/compose-app)
    vars='{"compose_app_env":{"TESTE":"it'"'"'s $ok"}}'
    verify='docker info --format "{{.LiveRestoreEnabled}}" | grep -qx true &&
      systemctl start docker-cleanup.service &&
      docker inspect "$(docker ps -qf name=whoami)" --format "{{json .Config.Env}}" | grep -qF "it'"'"'s \$ok" &&
      systemctl restart docker && sleep 3 && iptables -S DOCKER-USER | grep -q DROP' ;;
  monitoring)
    playbooks=(docker/docker-install monitoring/prometheus-grafana monitoring/uptime-kuma)
    vars="{\"monitoring_stack_grafana_password\":\"$secret\"}"
    verify="for i in \$(seq 20); do
        up=\$(curl -fsS 'http://127.0.0.1:9090/api/v1/query?query=sum(up)' | jq -r '.data.result[0].value[1]'); [ \"\$up\" = 3 ] && break; sleep 3
      done; [ \"\$up\" = 3 ] && curl -fsS -u admin:$secret http://127.0.0.1:3030/api/datasources | jq -e '.[0].name == \"Prometheus\"' && curl -fsSL -o /dev/null http://127.0.0.1:3001" ;;
  k3s)
    playbooks=(kubernetes/k3s)
    verify='k3s kubectl get nodes' ;;
  dokku)
    playbooks=(paas/dokku)
    ssh-keygen -q -t ed25519 -N '' -C ci -f "$work/key"
    vars="{\"dokku_domain\":\"dokku.test\",\"dokku_admin_ssh_key\":\"$(cat "$work/key.pub")\"}"
    fingerprint=$(ssh-keygen -lf "$work/key.pub" | cut -d' ' -f2)
    verify="dokku apps:create teste && dokku domains:report teste | grep -q teste.dokku.test && dokku ssh-keys:list | grep -qF '$fingerprint'" ;;
  coolify)
    playbooks=(paas/coolify)
    vars="{\"coolify_root_username\":\"admin\",\"coolify_root_email\":\"admin@example.com\",\"coolify_root_password\":\"Aa1!$secret\"}" ;;
  caprover-check)
    # Só a auditoria: aceitar os termos do CapRover é uma decisão de quem instala
    playbooks=(paas/caprover)
    vars='{"caprover_check_only":true}'
    must_log='Preflight summary' ;;
  *) echo "Cenário desconhecido: $scenario" >&2; exit 2 ;;
esac
echo "$vars" > "$work/vars.json"
cat > "$work/hosts.yml" <<'Y'
all:
  hosts:
    localhost:
      ansible_connection: local
  children:
    k3s_server:
      hosts:
        localhost:
Y

run() {
  local pb
  for pb in "${playbooks[@]}"; do
    ansible-playbook -i "$work/hosts.yml" -e target_hosts=localhost -e "@$work/vars.json" "playbooks/$pb.yml"
  done
}

run
run | tee "$work/second.log"
if grep -E '^localhost.*changed=[1-9]' "$work/second.log"; then
  echo "FALHOU: $scenario não é idempotente" >&2
  exit 1
fi
grep -qF "$must_log" "$work/second.log"
sudo bash -c "$verify"
echo "PASSOU: $scenario"
