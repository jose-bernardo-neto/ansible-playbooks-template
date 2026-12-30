# Referências

Os playbooks deste repositório foram escritos de raiz. Estas fontes serviram para escolher práticas, valores e
procedimentos de instalação.

## Repositórios

| Fonte | Licença | O que inspirou |
| --- | --- | --- |
| [do-community/ansible-playbooks](https://github.com/do-community/ansible-playbooks) | MIT | Playbooks pequenos, um por objetivo |
| [geerlingguy/ansible-for-devops](https://github.com/geerlingguy/ansible-for-devops) | MIT | Exemplos por área |
| [geerlingguy/ansible-role-docker](https://github.com/geerlingguy/ansible-role-docker) | MIT | Repositório Docker com `deb822_repository`, pacotes em conflito |
| [geerlingguy/ansible-role-security](https://github.com/geerlingguy/ansible-role-security) | MIT | Âmbito mínimo de SSH, Fail2ban e atualizações automáticas |
| [dev-sec/ansible-collection-hardening](https://github.com/dev-sec/ansible-collection-hardening) | Apache-2.0 | Parâmetros sysctl |
| [k3s-io/k3s-ansible](https://github.com/k3s-io/k3s-ansible) | Apache-2.0 | Separação entre servidor e agentes |

## Documentação oficial

- [Perfis do ansible-lint](https://docs.ansible.com/projects/lint/profiles/): o repositório usa o perfil `production`
- [Coolify: firewall](https://coolify.io/docs/core/infrastructure/servers/firewall)
- [Dokploy: instalação](https://docs.dokploy.com/docs/core/installation)
- [CapRover: primeiros passos](https://caprover.com/docs/get-started.html)
- [Dokku: instalação em Debian](https://github.com/dokku/dokku/blob/master/docs/getting-started/install/debian.md)

## Quando precisares de mais

- Conformidade CIS: [ansible-lockdown/UBUNTU24-CIS](https://github.com/ansible-lockdown/UBUNTU24-CIS)
- Hardening mais extenso: [konstruktoid/ansible-role-hardening](https://github.com/konstruktoid/ansible-role-hardening)
- Monitorização nativa: [prometheus-community/ansible](https://github.com/prometheus-community/ansible)
- Kubernetes em alta disponibilidade: [kubernetes-sigs/kubespray](https://github.com/kubernetes-sigs/kubespray)
- Serviços self-hosted em Docker: [mother-of-all-self-hosting/mash-playbook](https://github.com/mother-of-all-self-hosting/mash-playbook) (AGPL-3.0)
