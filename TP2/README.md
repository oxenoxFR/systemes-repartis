# TP2 — Cluster de haute disponibilité avec Pacemaker/Corosync

J'ai repris les trois VM du TP1. J'ai désinstallé keepalived et je l'ai remplacé par un cluster **Pacemaker 2.1.5 / Corosync 3.1.7** (`pcs` 0.11.5) nommé `oreade-ha`, sur n1 et n2. adm sert de client de test.

| VM | Rôle | Adresse |
|---|---|---|
| `oreade-adm` | client, sonde `watch-vip.sh` | 192.168.56.10 |
| `oreade-n1` | nœud du cluster | 192.168.56.11 |
| `oreade-n2` | nœud du cluster | 192.168.56.12 |
| VIP | ressource `oreade_vip` (IPaddr2) | 192.168.56.100 |

Le groupe `oreade_web` contient `oreade_vip`, puis `oreade_nginx` (systemd:nginx, `migration-threshold=2`, `failure-timeout=120s`). Propriétés du lab : `stonith-enabled=false`, `no-quorum-policy=ignore`, `resource-stickiness=100`.

## Livrables

1. [`tp2-cluster.txt`](tp2-cluster.txt) : `pcs status`, `corosync-cfgtool -s`, `crm_node -l`, extrait quorum de `corosync.conf` (+ `corosync-quorumtool -s`)
2. [`tp2-two-node.md`](tp2-two-node.md) : ce que fait `two_node: 1`, et pourquoi c'est nécessaire et dangereux
3. [`tp2-ressources.txt`](tp2-ressources.txt) : `pcs resource config oreade_web`, `pcs property config`, `pcs status`, `pcs constraint --full`, curl sur la VIP
4. [`tp2-bascules.md`](tp2-bascules.md) : tableau des cinq RTO et extrait de journal de la 3.3
5. Les cinq logs : [`preuves/`](preuves/) `tp2-standby.log`, `tp2-move.log`, `tp2-kill1.log`, `tp2-kill2.log`, `tp2-poweroff.log`
6. [`tp2-reponses.md`](tp2-reponses.md) : les questions des missions 1.3, 2.4 et 3.1
7. Snapshot `fin-TP2` sur les trois VM : [`captures/16-criteres-snapshots.png`](captures/16-criteres-snapshots.png)

Bonus : [`tp2-bonus.md`](tp2-bonus.md) (préférence `prefers n1=50` contre stickiness, simulation avec `crm_simulate`).

## Résultats

| Scénario | RTO |
|---|---|
| standby | ≈ 2,6 s |
| move | ≈ 2,6 s |
| 1ᵉʳ kill de nginx (redémarré sur place) | ≈ 13,5 s |
| 2ᵉ kill (le groupe part sur l'autre nœud) | ≈ 17,5 s |
| poweroff du nœud actif | ≈ 6,6 s |

Au retour d'un nœud, le service ne revient pas (stickiness), au contraire de la préemption VRRP du TP1.

## Captures

| | |
|---|---|
| Prérequis : keepalived retiré, pas de VIP | [01](captures/01-prerequis.png) |
| 1.1 Installation, pcsd, hacluster | [02](captures/02-installation.png) |
| 1.2 Authentification et création du cluster | [03](captures/03-creation-cluster.png) |
| 1.3 Appartenance (`pcs status`, knet, quorum, `two_node`) | [04](captures/04-appartenance.png) |
| 2.1 à 2.3 Propriétés et ressources | [05](captures/05-ressources.png) |
| 2.3 et 2.4 Groupe, contraintes, validation | [06](captures/06-validation.png) |
| 3.1 Standby | [07](captures/07-standby.png) |
| 3.1 Move et contrainte `cli-prefer` | [08](captures/08-move.png) |
| 3.2 1ᵉʳ kill | [09](captures/09-kill1.png) |
| 3.2 2ᵉ kill, failcount = 2 | [10](captures/10-kill2.png) |
| 3.3 Poweroff et journal | [11](captures/11-poweroff.png) |
| 3.3 Retour de n2 : le service reste sur n1 | [12](captures/12-retour-n2.png) |
| Bonus : préférence n1=50 | [13](captures/13-bonus-preference.png) |
| Bonus : `crm_simulate`, poids 150/200/201 | [14](captures/14-bonus-simulation.png) |
| La VIP dans le navigateur de l'hôte | [15](captures/15-navigateur-vip.png) |
| Critères de réussite et snapshots `fin-TP2` | [16](captures/16-criteres-snapshots.png) |

## Problème rencontré

Dans `/etc/hosts`, l'image cloud Debian associait le nom de la machine à `127.0.1.1` (`127.0.1.1 n1`). Un nœud de cluster ne doit pas résoudre son propre nom en adresse de boucle locale, sinon Corosync risque de s'y lier. J'ai supprimé cette ligne sur les trois VM avant de créer le cluster. Ensuite, `corosync-cfgtool -s` affichait bien `addr = 192.168.56.11`.

## Scripts

- [`../TP1/scripts/watch-vip.sh`](../TP1/scripts/watch-vip.sh) : la même sonde qu'au TP1
- [`scripts/capture-terminal.sh`](scripts/capture-terminal.sh) : exécute les commandes et transforme leur vraie sortie en image
