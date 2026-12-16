# TP3 — Ansible pour l'automatisation de l'administration

J'ai transformé la configuration du service en code. adm est devenu le contrôleur Ansible (ansible-core 2.14.18) et pilote n1 et n2 avec un compte `ansible` (clé SSH, sudo). Le dépôt `oreade-infra` contient un inventaire, un rôle `web` idempotent et un playbook de rolling update qui coopère avec le cluster Pacemaker du TP2.

## Livrables

1. [`tp3-oreade-infra.tgz`](tp3-oreade-infra.tgz) : le dépôt sans `.git` (copie lisible dans [`oreade-infra/`](oreade-infra/))
2. [`tp3-inventaire.txt`](tp3-inventaire.txt) : `ansible-inventory --graph`, `ansible web -m ping` (deux `pong`), `crm_node -l`
3. [`tp3-idempotence.txt`](tp3-idempotence.txt) : le `--check --diff` initial, l'application, puis deux passages à `changed=0`
4. [`tp3-rolling.log`](tp3-rolling.log) : le log de la sonde pendant la mise à jour, avec les comptages
5. [`tp3-reponses.md`](tp3-reponses.md) : questions 2.2 et 3.3, et le bonus
6. [`tp3-git-log.txt`](tp3-git-log.txt) : 3 commits
7. Snapshot `fin-TP3` sur les trois VM : [capture 13](captures/13-archive-snapshots.png)

## Résultats

| Critère | Résultat |
|---|---|
| `ansible web -m ping` sans mot de passe | `pong` sur n1 et n2 |
| 2ᵉ passage de `site.yml` | `changed=0` sur les deux (3ᵉ aussi) |
| nginx dans systemd | `disabled` sur les deux nœuds |
| En-tête de la VIP | `X-App-Version: 1.1` |
| Version dans `index.html` | 1.1 sur n1 et n2 |
| Sonde pendant le rolling update | **0 erreur 5xx**, 10 `000` (2 coupures ≈ 3 s), 79 × 200 |
| `pcs status nodes` | aucun nœud en standby, aucune contrainte `cli-` |

## Captures

| | |
|---|---|
| 1.1 Compte `ansible` | [01](captures/01-compte-ansible.png) |
| 1.2 Contrôleur et clés SSH | [02](captures/02-controleur-cles.png) |
| 1.3 Dépôt, inventaire, ping | [03](captures/03-inventaire.png) |
| 2.1 Rôle `web` | [04](captures/04-role-web.png) |
| 2.2 `--check --diff` | [05](captures/05-check-diff.png) |
| 2.3 Application puis `changed=0` | [06](captures/06-idempotence.png) |
| 2.3 et 2.4 Le cluster pilote toujours, 1ᵉʳ commit | [07](captures/07-cluster-git.png) |
| 3.2 Rolling update | [08](captures/08-rolling-update.png) |
| 3.2 et 3.3 Mesures et état final | [09](captures/09-mesures-etat-final.png) |
| Bonus : Vault | [10](captures/10-bonus-vault.png) |
| Bonus : dérive détectée puis corrigée | [11](captures/11-bonus-derive.png) |
| La VIP en 1.1 dans le navigateur | [12](captures/12-navigateur-vip-1.1.png) |
| Archive, `git log`, snapshots | [13](captures/13-archive-snapshots.png) |

## Ce que j'ai adapté

- `ssh-copy-id` demande le mot de passe de façon interactive : je l'ai passé avec `sshpass`. Ensuite, j'ai **verrouillé** le mot de passe provisoire (`passwd -l ansible`), donc le compte n'accepte plus que la clé.
- Pour le Vault, j'ai utilisé `--vault-password-file ~/.vault_pass` (droits 600, **hors du dépôt**) au lieu de `--ask-vault-pass`, qui est interactif. Le contenu chiffré est le même. Ce mot de passe est masqué dans la capture 10 : publié à côté du fichier chiffré, il annulerait le chiffrement.
