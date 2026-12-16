# TP3 — Réponses aux questions

## 2.2 — Les écarts révélés par `--check --diff` sur n2

Le `--check --diff` n'a rien modifié. Sur n2, il a trouvé 3 écarts entre ce que j'avais fait à la main au TP1 et ce que décrit le code :

| Fichier | Lignes de différence |
|---|---|
| `/var/www/oreade/index.html` | `+<p>Deploye par Ansible</p>` |
| `/etc/nginx/sites-available/oreade` | `+# Fichier gere par Ansible - toute modification locale sera ecrasee` et `+    add_header X-App-Version "1.0" always;` |
| paquets | `iputils-arping` à installer |

Dans mon lab, n1 avait exactement les mêmes écarts : je n'ai pas trouvé de différence entre n1 et n2, car j'avais posé les deux à partir des mêmes fichiers d'annexe. Le diff montre surtout ce qui manquait par rapport au code. Après application, les deux nœuds sont identiques par construction.

## 3.3 — `serial: 1` contre `max_fail_percentage: 0`

- **`serial: 1`** traite **un nœud à la fois** : pendant que n1 est en standby, n2 garde le service. Sans lui, Ansible mettrait n1 et n2 en standby **en même temps**, et le service serait coupé entièrement. `max_fail_percentage` n'empêche pas cela : il ne réagit qu'après un échec.
- **`max_fail_percentage: 0`** **arrête tout au premier échec** : si n1 échoue, n2 n'est jamais touché, et il garde l'ancienne version, qui fonctionne. `serial: 1` seul ne garantit pas cela dans le cas général : avec un lot de plusieurs nœuds, par exemple un 3ᵉ nœud et `serial: 2`, Ansible continuerait tant que tout le lot n'a pas échoué.

**Sans `crm_resource --wait`** : `pcs node standby` rend la main tout de suite, alors que le cluster déplace encore les ressources. La tâche suivante (« nginx ne tourne plus ») échouerait, ou je déploierais pendant la bascule. Pire, au 2ᵉ nœud, je pourrais mettre n2 en standby avant que le groupe ait fini de redémarrer sur n1. Aucun nœud ne servirait alors, et la coupure serait plus longue.

## Mesure de la coupure (mission 3.2)

Sur 89 sondes, j'ai eu **0 erreur 5xx**, 79 réponses 200 et 10 sondes `000`, en deux coupures de 5 sondes (≈ 3 s), une par standby. Il n'y a pas de 5xx parce que nginx s'arrête proprement : la connexion est refusée (`000`), le serveur ne renvoie jamais d'erreur 502.

Pour aller vers zéro, on pourrait traiter **le nœud passif en premier**. Il ne porte pas la VIP, donc son standby ne coupe rien, et on n'aurait plus qu'**une** bascule au lieu de deux. Une coupure nulle demanderait de l'actif/actif derrière un répartiteur, comme le bonus du TP1.

## Bonus — `--check --diff` comme audit de conformité

**Pourquoi c'est le bon outil :** il compare l'état réel au code **sans rien modifier**, il montre la ligne exacte qui a dérivé (`-worker_connections 64` / `+worker_connections 768`), et le récapitulatif `changed=1` donne le nombre d'écarts par hôte. On peut donc le lancer en production à tout moment.

**Sa limite :** il ne voit que **ce qui est décrit dans le code**.
- Une ligne ajoutée à la main ailleurs dans `nginx.conf`, un site supplémentaire dans `sites-enabled` ou un paquet installé en plus restent invisibles.
- Les tâches `command`/`shell` sont sautées en mode check (`nginx -t` était `skipping`).
- Il ne voit pas l'état d'exécution : un fichier peut être conforme alors que nginx ne l'a pas rechargé.
