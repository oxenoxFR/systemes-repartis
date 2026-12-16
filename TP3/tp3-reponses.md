# TP3 — Réponses aux questions

## 2.2 — Écarts trouvés sur n2 par `--check --diff`

| Fichier | Différence |
|---|---|
| `index.html` | `+<p>Deploye par Ansible</p>` |
| site nginx `oreade` | `+# Fichier gere par Ansible…` et `+add_header X-App-Version "1.0" always;` |
| paquets | `iputils-arping` manquant |

n1 avait exactement les mêmes écarts : je les avais configurés tous les deux à partir des mêmes fichiers.

## 3.3 — `serial: 1` contre `max_fail_percentage: 0`

- **`serial: 1`** traite un nœud à la fois, donc l'autre garde le service. Sans lui, n1 et n2 passeraient en standby **en même temps** : coupure totale.
- **`max_fail_percentage: 0`** arrête tout au premier échec : le nœud suivant n'est pas touché et garde l'ancienne version, qui fonctionne. `serial` seul ne le garantit pas si un lot contient plusieurs nœuds.
- **Sans `crm_resource --wait`**, `pcs node standby` rend la main tout de suite. Je déploierais pendant la bascule, ou je mettrais le 2ᵉ nœud en standby avant que le groupe soit reparti sur le 1ᵉʳ : plus aucun nœud ne servirait.

## Mesure (3.2)

Sur 89 sondes : **0 erreur 5xx**, 79 × 200, 10 × `000`, soit 2 coupures d'environ 3 s (une par standby). Traiter d'abord le nœud passif n'en laisserait qu'une.

## Bonus — `--check --diff` pour l'audit

- **Atout :** il compare le réel au code sans rien modifier et montre la ligne exacte qui a dérivé (`64` → `768`).
- **Limite :** il ne voit que ce qui est décrit dans le code. Une ligne ajoutée ailleurs, un site ou un paquet en plus lui échappent. Il saute aussi les tâches `command` (`nginx -t`) et ne vérifie pas si nginx a rechargé sa configuration.
