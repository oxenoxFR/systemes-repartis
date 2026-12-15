# TP2 — Bonus : préférence de nœud et simulation à froid

J'ai d'abord mis le groupe sur n2 (`pcs resource move oreade_web n2`, sans contrainte résiduelle), puis j'ai ajouté `pcs constraint location oreade_web prefers n1=50`.

**Ma prédiction.** 50 < 100 (stickiness), donc le groupe reste sur n2.

**Ce que montre `crm_simulate -LS`.** La *Transition Summary* est vide : aucune action prévue. Les scores (`crm_simulate -Ls`) expliquent pourquoi :

```
oreade_vip allocation score on n1: 50
oreade_vip allocation score on n2: 200
```

Sur n2, le score est **200 et pas 100** : la stickiness s'applique à chaque ressource du groupe (VIP + nginx = 2 × 100), et le groupe additionne les scores de ses membres.

**Le groupe revient-il sur n1 après son redémarrage ?** Non. J'ai redémarré n1 pour de vrai : 116 sondes sur 116 servies par n2, et le groupe est resté sur n2.

**Quel poids faut-il pour qu'il revienne ?** Il faut un poids **strictement supérieur à 200**. Je l'ai testé sur des **copies** de la CIB (`pcs cluster cib fichier` + `pcs -f fichier …` + `crm_simulate -x fichier -S`), sans toucher à la production :

| `prefers n1=` | Transition prévue |
|---|---|
| 150 | aucune |
| 200 | aucune (égalité : on reste) |
| **201** | `Move oreade_vip (n2 -> n1)`, `Move oreade_nginx (n2 -> n1)` |

C'est exactement ce que voulait Oréade : n1 est préféré au placement initial, mais pas de bascule automatique à son retour. J'ai laissé la contrainte `prefers n1=50` en place. Elle ne vient pas d'un `move` : c'est une préférence voulue.

Sorties complètes : `preuves/tp2-bonus.txt`, captures 13 et 14.
