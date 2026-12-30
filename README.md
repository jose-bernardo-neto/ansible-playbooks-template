# Ansible Playbooks Template

[![CI](https://github.com/jose-bernardo-neto/ansible-playbooks-template/actions/workflows/ci.yml/badge.svg)](https://github.com/jose-bernardo-neto/ansible-playbooks-template/actions/workflows/ci.yml)

Templates de playbooks Ansible para preparar, proteger e operar servidores Debian e Ubuntu, organizados por área.
São escritos de raiz a partir de boas práticas públicas ([referências](docs/referencias.md)) e testados em cada alteração.

**Sistemas suportados:** Debian 12+ e Ubuntu 22.04+ (testado em Debian 13 e Ubuntu 24.04). Requer ansible-core 2.18+.

## Começar

```bash
git clone https://github.com/jose-bernardo-neto/ansible-playbooks-template.git
cd ansible-playbooks-template
ansible-galaxy collection install -r requirements.yml

# Cria o teu inventário (tudo em inventories/, exceto example/, é ignorado pelo git)
cp -r inventories/example inventories/producao

# Primeiro acesso, ainda como root; depois, com o utilizador criado
ansible-playbook -i inventories/producao playbooks/essentials/server-bootstrap.yml -e ansible_user=root
ansible-playbook -i inventories/producao playbooks/hardening-security/baseline.yml
```

Por omissão, os playbooks correm no grupo `servers`. Para escolher outro alvo: `-e target_hosts=db-01`.
Para ver o que mudaria sem alterar nada: `--check --diff` (numa primeira instalação, alguns passos dependem de pacotes
ainda por instalar e podem falhar neste modo).

## Playbooks

### Essentials: [`playbooks/essentials`](playbooks/essentials)

| Playbook | O que faz |
| --- | --- |
| `server-bootstrap.yml` | Pacotes base, fuso horário, NTP e utilizador administrador com chave SSH |
| `system-update.yml` | Atualiza pacotes, um servidor de cada vez, com reinício opcional |
| `swap-file.yml` | Cria swap persistente e ajusta a swappiness |

### Hardening e segurança: [`playbooks/hardening-security`](playbooks/hardening-security)

| Playbook | O que faz |
| --- | --- |
| `baseline.yml` | Corre todos os seguintes pela ordem recomendada |
| `ssh-hardening.yml` | Só chaves, sem root, algoritmos modernos e proteção contra ficares sem acesso |
| `firewall-ufw.yml` | Nega tudo à entrada, exceto SSH e as portas indicadas |
| `fail2ban.yml` | Bane tentativas falhadas, com tempo de ban crescente |
| `kernel-sysctl.yml` | Parâmetros de kernel e rede; não altera `ip_forward`, de que Docker e Kubernetes precisam |
| `auto-updates.yml` | Atualizações automáticas de segurança |
| `auditd.yml` | Regista alterações a contas, sudo, SSH e módulos do kernel |
| `lynis-audit.yml` | Mede o nível de proteção e guarda o relatório |

### Docker: [`playbooks/docker`](playbooks/docker)

| Playbook | O que faz |
| --- | --- |
| `docker-install.yml` | Docker Engine, Buildx e Compose do repositório oficial, com rotação de logs |
| `docker-hardening.yml` | `no-new-privileges`, `icc=false`, `live-restore` |
| `docker-firewall.yml` | Filtra as portas publicadas, que contornam o UFW |
| `docker-cleanup.yml` | Limpeza semanal de imagens e containers sem uso |
| `compose-app.yml` | Publica uma aplicação com Docker Compose |

### Plataformas PaaS: [`playbooks/paas`](playbooks/paas)

| Playbook | Interface | Notas |
| --- | --- | --- |
| `coolify.yml` | Web | Precisa de 2 GB de RAM e de root por chave SSH |
| `dokploy.yml` | Web | Assenta em Docker Swarm e Traefik |
| `caprover.yml` | Web | Só Ubuntu 24.04. Exige que aceites os termos |
| `dokku.yml` | Linha de comandos | Mini-Heroku com `git push` |

Usa um servidor dedicado por PaaS: todos precisam das portas 80 e 443.

### Web: [`playbooks/web`](playbooks/web)

| Playbook | O que faz |
| --- | --- |
| `caddy.yml` | Reverse proxy com HTTPS automático |
| `nginx-proxy.yml` | Reverse proxy com Nginx e Let's Encrypt opcional |

### Bases de dados: [`playbooks/databases`](playbooks/databases)

| Playbook | O que faz |
| --- | --- |
| `postgresql.yml` | PostgreSQL 18 do repositório oficial, com utilizadores e bases de dados |
| `redis.yml` | Redis com palavra-passe e limite de memória |

### Monitorização: [`playbooks/monitoring`](playbooks/monitoring)

| Playbook | O que faz |
| --- | --- |
| `node-exporter.yml` | Métricas do servidor, com binário validado por checksum |
| `prometheus-grafana.yml` | Prometheus, Grafana, node_exporter e cAdvisor, com alertas básicos |
| `uptime-kuma.yml` | Página de estado e alertas de disponibilidade |

### Backup: [`playbooks/backup`](playbooks/backup)

| Playbook | O que faz |
| --- | --- |
| `restic-backup.yml` | Backups cifrados para S3, SFTP, B2 ou disco, com retenção |
| `postgres-backup.yml` | Dump diário de cada base de dados PostgreSQL |

### Kubernetes: [`playbooks/kubernetes`](playbooks/kubernetes)

| Playbook | O que faz |
| --- | --- |
| `k3s.yml` | Cluster K3s com um servidor e vários agentes |

## Como está organizado

Cada playbook é curto e usa um role ao lado, em `playbooks/<área>/roles/`. As opções, comentadas, estão em
`roles/<nome>/defaults/main.yml`. Redefine-as em `inventories/<ambiente>/group_vars/`, sem alterar os roles.

Para levar só uma área para outro projeto, copia `playbooks/<área>` e `playbooks/shared`
(o `dokku.yml` usa também `playbooks/docker`).

## Segredos

Nunca escrevas palavras-passe em texto simples. Cifra-as com o Ansible Vault:

```bash
ansible-vault encrypt_string --name redis_password
ansible-playbook -i inventories/producao playbooks/databases/redis.yml --ask-vault-pass
```

## Cuidados

- **SSH:** mantém uma segunda sessão aberta quando correres `ssh-hardening.yml` ou `firewall-ufw.yml`.
- **Docker e UFW:** as portas publicadas pelo Docker ignoram o UFW. Publica em `127.0.0.1` ou usa `docker-firewall.yml`.
- **PaaS:** cria a conta de administrador logo após a instalação. Até lá, qualquer visitante o pode fazer.
- **Instaladores oficiais:** Coolify, Dokploy, CapRover e K3s correm scripts dos respetivos projetos como root. Revê-os
  antes de os usares em produção.
- **Windows:** o Ansible não corre nativamente em Windows; usa WSL. Em `/mnt/c` o Ansible ignora o `ansible.cfg`, por isso
  clona o repositório dentro do WSL.

## Testes

```bash
yamllint . && ansible-lint
tests/run-container.sh debian:13 redis   # requer Podman; --list mostra os cenários
```

Cada cenário executa o playbook, repete-o para confirmar que nada muda à segunda vez e verifica o resultado (por exemplo,
restaura o backup que acabou de criar). Os que precisam de um kernel real correm nas VMs do GitHub Actions.

O que não é testado: a instalação do CapRover (exige aceitar os termos; só a auditoria prévia corre), o K3s com mais de um
nó, a emissão de certificados Let's Encrypt (precisa de um domínio público) e o reinício em `system-update.yml`.

## Licença

[MIT](LICENSE)
