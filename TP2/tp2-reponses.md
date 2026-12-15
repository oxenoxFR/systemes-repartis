# TP2 — Réponses aux questions

## Mission 1.3 — `two_node: 1`

Voir [`tp2-two-node.md`](tp2-two-node.md). En bref : la directive met le quorum à 1 vote, ce qui permet au survivant de continuer. Mais en cas de coupure réseau, les deux nœuds gardent le quorum, donc seul le fencing peut éviter le split-brain.

## Mission 2.4 — Quelle exigence du TP1 chaque élément satisfait-il ?

| Élément | Exigence du tableau du TP1 |
|---|---|
| Le **groupe** `oreade_web` | « Rien ne garantit l'ordre VIP / service » → l'ordre est garanti (VIP puis nginx au démarrage, ordre inverse à l'arrêt) et les deux sont toujours sur le même nœud (colocation). `pcs constraint --full` est vide : c'est le groupe qui porte ces contraintes. |
| `resource-stickiness=100` | « La préemption bascule inutilement » → la ressource reste là où elle tourne. Vérifié : au retour de n2 (3.3), puis de n1 (bonus), rien n'a bougé. |
| `migration-threshold=2` | « Aucun compteur d'échecs ni politique de reprise » → 1ᵉʳ échec : redémarrage sur place ; 2ᵉ échec : déplacement vers l'autre nœud. `failure-timeout=120s` efface le compteur après 2 min sans échec. |

Il reste deux exigences : le **quorum/fencing** (désactivé ici, ce sera le TP5 avec qdevice) et le **stockage partagé** (pas traité).

## Mission 3.1 — Pourquoi `move-with-constraint` (et `ban`) doit toujours être suivi de `clear`

Pour déplacer la ressource, `move-with-constraint` crée une contrainte de localisation **permanente** :

```
Node: n1 (score:INFINITY) (role:Started) (id:cli-prefer-oreade_web)
```

(`ban` crée l'inverse : `cli-ban-…` avec un score de -INFINITY.) Cette contrainte ne disparaît pas toute seule. Si je l'oublie :

- avec `prefer` à INFINITY, le groupe revient **toujours** sur n1 dès qu'il est disponible, ce qui annule la stickiness et recrée exactement la préemption du TP1 ;
- avec `ban`, le nœud est **interdit**. Si l'autre nœud tombe plus tard, le service ne peut aller nulle part et s'arrête, alors qu'un nœud sain est disponible.

Le piège, c'est que la contrainte est invisible dans `pcs status`, et peut rester des mois. `pcs resource clear oreade_web` la supprime (`Removing constraint: cli-prefer-oreade_web`). Depuis pcs 0.11, `pcs resource move` le fait automatiquement, ce que j'ai vérifié au bonus (« Location constraint created to move resource 'oreade_web' has been removed »).
