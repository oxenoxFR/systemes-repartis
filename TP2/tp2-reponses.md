# TP2 — Réponses aux questions

## 1.3 — `two_node: 1`

Voir [`tp2-two-node.md`](tp2-two-node.md).

## 2.4 — Exigences du TP1 satisfaites

| Élément | Exigence du TP1 |
|---|---|
| Le groupe | Ordre (VIP puis nginx, arrêt inverse) + même nœud. `pcs constraint --full` est vide : c'est le groupe qui porte ces contraintes. |
| `resource-stickiness=100` | Plus de préemption : la ressource reste où elle tourne. |
| `migration-threshold=2` | Compteur d'échecs : 1ᵉʳ échec → redémarrage sur place, 2ᵉ échec → bascule. |

Il reste le fencing/quorum (TP5) et le stockage partagé.

## 3.1 — Pourquoi `clear` après `move-with-constraint` ou `ban`

Ces commandes créent une contrainte **permanente** : `cli-prefer-oreade_web` (score INFINITY) pour `move-with-constraint`, ou `cli-ban-…` (score -INFINITY) pour `ban`. Si on l'oublie :

- avec `prefer`, le groupe revient toujours sur n1 : c'est la préemption du TP1 ;
- avec `ban`, le nœud reste interdit : si l'autre tombe, le service n'a plus nulle part où aller.

Elle n'apparaît pas dans `pcs status`. `pcs resource clear oreade_web` la supprime.
