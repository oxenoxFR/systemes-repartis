# TP2 — Les trois bascules (mission 3)

Ma sonde `watch-vip.sh` tourne sur adm et interroge `/health` sur la VIP toutes les ≈ 0,5 s (`000` = pas de réponse). Le RTO est le temps entre la première sonde en échec et la première sonde OK sur le nouveau porteur.

| Scénario | RTO mesuré | Mécanisme de détection | Visible du client ? |
|---|---|---|---|
| 3.1 standby | **≈ 2,6 s** (5 sondes en échec) | Aucun : je demande la bascule (`pcs node standby n1`) | Oui, brièvement : arrêt propre de nginx puis de la VIP sur n1, puis démarrage dans l'ordre sur n2 |
| 3.1 move | **≈ 2,6 s** (5 sondes) | Aucun : `pcs resource move-with-constraint oreade_web n1` | Oui, brièvement (même séquence, de n2 vers n1) |
| 3.2 1ᵉʳ kill | **≈ 13,5 s** (26 sondes) | Moniteur de `oreade_nginx` (toutes les 15 s) : `not running` à 13:11:10, puis redémarrage **sur place** sur n1 | Oui : rien ne répond tant que le moniteur n'est pas passé |
| 3.2 2ᵉ kill | **≈ 17,5 s** (33 sondes) | Moniteur : 2ᵉ échec à 13:11:45 → `fail-count = 2` = `migration-threshold` → le groupe part sur n2 | Oui : détection + arrêt sur n1 + démarrage sur n2 |
| 3.3 poweroff | **≈ 6,6 s** (8 sondes) | Corosync : token perdu (3000 ms) + consensus (3600 ms) → `Node n2 state is now lost`, n1 démarre le groupe | Oui, quelques secondes |

Logs bruts : `preuves/tp2-standby.log`, `tp2-move.log`, `tp2-kill1.log`, `tp2-kill2.log`, `tp2-poweroff.log`.

## Ce que j'en retiens

- **La bascule planifiée est la moins chère** : ≈ 2,6 s, sans aucune détection à attendre. Toute maintenance doit passer par `standby` ou `move`.
- **Le processus qui meurt coûte le plus cher** (13 à 17 s), alors que c'est la panne la plus banale : tout dépend de l'intervalle du moniteur (15 s). Le délai varie selon le moment du kill dans le cycle du moniteur (≈ 10 s au 1ᵉʳ kill, ≈ 14 s au 2ᵉ). Un intervalle plus court réduirait le RTO, au prix de plus de sondes.
- **La perte d'un serveur** est détectée par Corosync en ≈ 4 à 6 s (token + consensus), indépendamment du moniteur.
- **Retour du nœud** : après le redémarrage de n2, le service est **resté sur n1** (97 sondes sur 97 servies par n1, capture 12). C'est l'effet de `resource-stickiness=100`, au contraire de la préemption VRRP du TP1, qui rebasculait pour rien.

## Extrait de journal de la mission 3.3 (sur n1, le survivant)

```
13:12:17 corosync [TOTEM ] Token has not been received in 2250 ms
13:12:18 corosync [TOTEM ] A processor failed, forming new configuration: token timed out (3000ms), waiting 3600ms for consensus.
13:12:21 corosync [QUORUM] Members[1]: 1
13:12:21 pacemaker-controld notice: Node n2 state is now lost
13:12:22 pacemaker-schedulerd notice: On loss of quorum: Ignore
13:12:22 pacemaker-schedulerd warning: Blind faith: not fencing unseen nodes
```

La dernière ligne est importante : sans fencing, Pacemaker reprend les ressources **en supposant** que n2 est vraiment éteint (« blind faith »). Ici c'était vrai, mais si n2 avait seulement perdu le réseau, il aurait gardé la VIP lui aussi. Journal complet : `preuves/tp2-journal-poweroff.txt`.
