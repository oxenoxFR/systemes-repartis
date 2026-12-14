# TP1 — Configuration de la redondance des services sur plusieurs serveurs

J'ai monté trois VM Debian 12 sous VirtualBox, sur le réseau host-only 192.168.56.0/24 :

| VM | Rôle | Adresse |
|---|---|---|
| `oreade-adm` | client, sonde, répartiteur (bonus) | 192.168.56.10 |
| `oreade-n1` | nginx + keepalived MASTER (priorité 150) | 192.168.56.11 |
| `oreade-n2` | nginx + keepalived BACKUP (priorité 100) | 192.168.56.12 |
| VIP `www.oreade.lab` | adresse flottante VRRP | 192.168.56.100 |

## Livrables

1. [`tp1-mission1.txt`](tp1-mission1.txt) : sorties curl des deux nœuds et réponse sur l'adresse de publication
2. [`keepalived-n1.conf`](keepalived-n1.conf) et [`keepalived-n2.conf`](keepalived-n2.conf) : ils ne diffèrent que par `router_id`, `state` et `priority`
3. [`tp1-vip.txt`](tp1-vip.txt) : `ip -4 addr show enp0s8` des deux nœuds et curl sur la VIP
4. [`tp1-rto.md`](tp1-rto.md) : mesures d'indisponibilité (≈ 6 s pour la panne de service, ≈ 3 à 4 s pour la panne brutale) et explications
5. [`tp1-limites.md`](tp1-limites.md) : tableau des limites, qui sert de cahier des charges au TP2
6. Snapshot `fin-TP1` sur les trois VM : [`captures/10-snapshots-fin-TP1.png`](captures/10-snapshots-fin-TP1.png)

Explication de chaque directive (keepalived, script de santé, nginx, répartiteur) : [`tp1-directives.md`](tp1-directives.md)

Bonus : [`tp1-bonus-lb.txt`](tp1-bonus-lb.txt) (répartition de charge ou bascule).

## Captures

| | |
|---|---|
| Mission 1 : les deux nœuds répondent | [01](captures/01-mission1-curl.png) |
| Mission 2 : la VIP est sur un seul nœud | [02](captures/02-vip-un-seul-noeud.png) |
| La VIP est accessible depuis le navigateur de l'hôte | [03](captures/03-navigateur-hote-vip.png) |
| 3.1 Panne de service : RTO | [04](captures/04-rto-panne-service.png) |
| 3.2 Panne brutale : RTO | [05](captures/05-rto-panne-serveur.png) |
| 3.2 Préemption au retour de n1 | [06](captures/06-preemption.png) |
| 3.3 Fichier d'upload perdu après la bascule | [07](captures/07-perte-upload.png) |
| Split-brain et absence d'ordre service → VIP | [08](captures/08-split-brain.png) |
| Bonus : répartiteur de charge | [09](captures/09-bonus-lb.png) |
| Snapshots fin-TP1 | [10](captures/10-snapshots-fin-TP1.png) |

J'ai gardé les journaux bruts de ma sonde et les sorties de commandes dans [`preuves/`](preuves/).

## Scripts

- [`scripts/watch-vip.sh`](scripts/watch-vip.sh) : ma sonde, qui interroge la VIP toutes les 0,5 s et affiche l'heure, le code HTTP (`000` = pas de réponse) et le nœud qui répond (en-tête `X-Served-By`)
- [`scripts/mkvm.sh`](scripts/mkvm.sh) : le script avec lequel j'ai créé chaque VM : Debian 12 à partir de l'image cloud, configurée par cloud-init (NIC1 NAT → `enp0s3`, NIC2 host-only → `enp0s8`)
- [`scripts/ssh_config`](scripts/ssh_config) : accès SSH aux trois VM (`ssh -F scripts/ssh_config n1`)

## Problème rencontré : la VIP déjà occupée

Après avoir configuré keepalived, la VIP était bien sur n1, mais `curl http://192.168.56.100/` me renvoyait `Connection refused`. Avec `ip neigh`, j'ai vu que 192.168.56.100 répondait avec une MAC qui n'était pas celle de n1. Avec `VBoxManage list dhcpservers`, j'ai trouvé la cause : le serveur DHCP intégré de VirtualBox pour `vboxnet0` utilise par défaut **192.168.56.100**, la même adresse que la VIP.

Je l'ai déplacé :

```
VBoxManage dhcpserver modify --network=HostInterfaceNetworking-vboxnet0 \
  --server-ip=192.168.56.2 --lower-ip=192.168.56.200 --upper-ip=192.168.56.254 --netmask=255.255.255.0
```

`--server-ip` est l'adresse du serveur DHCP ; `--lower-ip` et `--upper-ip` sont les bornes de la plage distribuée. J'ai ensuite redémarré les VM pour relancer le serveur DHCP avec sa nouvelle adresse, et la VIP a répondu. J'en retiens qu'une IP flottante doit être libre sur tout le réseau.
