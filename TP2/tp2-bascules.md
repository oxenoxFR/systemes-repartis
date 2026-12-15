# TP2 — Les trois bascules

J'ai mesuré depuis adm avec `watch-vip.sh` (une sonde toutes les ≈ 0,5 s ; `000` = pas de réponse). Logs dans `preuves/`.

| Scénario | RTO mesuré | Mécanisme de détection | Visible du client ? |
|---|---|---|---|
| 3.1 standby | **≈ 2,6 s** (5 sondes) | Aucun : bascule demandée | Oui, brièvement |
| 3.1 move | **≈ 2,6 s** (5 sondes) | Aucun : bascule demandée | Oui, brièvement |
| 3.2 1ᵉʳ kill | **≈ 13,5 s** (26 sondes) | Moniteur nginx (15 s) → redémarrage sur place | Oui |
| 3.2 2ᵉ kill | **≈ 17,5 s** (33 sondes) | Moniteur → `fail-count = 2` = `migration-threshold` → le groupe part sur n2 | Oui |
| 3.3 poweroff | **≈ 6,6 s** (8 sondes) | Corosync : token perdu (3 s) + consensus (3,6 s) | Oui |

- La bascule planifiée est la moins chère : à utiliser pour toute maintenance.
- Le processus qui meurt coûte le plus cher : tout dépend de l'intervalle du moniteur (15 s).
- Au redémarrage de n2, le service **est resté sur n1** (97 sondes sur 97, capture 12) grâce à la stickiness, alors qu'au TP1 la préemption faisait rebasculer.

## Journal de la 3.3 (n1)

```
13:12:18 corosync [TOTEM ] A processor failed, forming new configuration: token timed out (3000ms), waiting 3600ms for consensus.
13:12:21 corosync [QUORUM] Members[1]: 1
13:12:21 pacemaker-controld notice: Node n2 state is now lost
13:12:22 pacemaker-schedulerd warning: Blind faith: not fencing unseen nodes
```

« Blind faith » : sans fencing, Pacemaker **suppose** que n2 est éteint. Si n2 avait seulement perdu le réseau, les deux nœuds auraient porté la VIP. Journal complet : `preuves/tp2-journal-poweroff.txt`.
