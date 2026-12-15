# TP2 — Bonus : préférence de nœud

Le groupe tourne sur n2, et j'ajoute `pcs constraint location oreade_web prefers n1=50`.

**Prédiction :** 50 < 100, donc le groupe reste sur n2. `crm_simulate -LS` le confirme : aucune transition prévue.

Les scores montrent n1 = 50 et n2 = **200**. La stickiness de 100 compte pour chacune des 2 ressources du groupe.

**Revient-il sur n1 après son redémarrage ?** Non. J'ai redémarré n1 : 116 sondes sur 116 ont été servies par n2.

**Poids nécessaire :** strictement plus de 200. Je l'ai testé avec `crm_simulate` sur des copies de la CIB, sans toucher à la production :

| `prefers n1=` | Résultat |
|---|---|
| 150 | reste sur n2 |
| 200 | reste sur n2 |
| **201** | `Move n2 -> n1` |

J'ai laissé `prefers n1=50` en place : c'est la préférence voulue par Oréade. Sorties dans `preuves/tp2-bonus.txt`.
