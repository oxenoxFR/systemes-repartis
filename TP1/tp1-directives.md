# TP1 — Explication des directives

## keepalived.conf

| Directive | Rôle |
|---|---|
| `enable_script_security` / `script_user root` | N'exécute que des scripts sûrs (non modifiables par un autre utilisateur), en root |
| `router_id n1` / `n2` | Nom du nœud dans les journaux (diffère entre les nœuds) |
| `vrrp_script chk_oreade` + `script` | Déclare la sonde de santé et la commande à lancer |
| `interval 2` | Lance le script toutes les 2 s |
| `timeout 3` | Échec si le script ne répond pas en 3 s |
| `fall 2` / `rise 2` | 2 échecs d'affilée → KO ; 2 succès d'affilée → OK |
| `weight -60` | Retire 60 à la priorité quand le service est KO (150 → 90) |
| `state MASTER` / `BACKUP` | État de départ (diffère entre les nœuds) |
| `interface enp0s8` | Carte qui envoie les annonces et porte la VIP |
| `virtual_router_id 51` | Numéro du groupe VRRP, identique sur les deux nœuds |
| `priority 150` / `100` | Le plus haut devient MASTER (diffère entre les nœuds) |
| `advert_int 1` | Une annonce par seconde |
| `auth_type PASS` / `auth_pass Oreade26` | Mot de passe commun des annonces (en clair, pas une vraie sécurité) |
| `virtual_ipaddress` | La VIP 192.168.56.100/24 |
| `track_script chk_oreade` | Relie la sonde à l'instance : c'est ce qui fait baisser la priorité |

## Script de santé

`curl -sf --max-time 2 -o /dev/null http://127.0.0.1/health` : `-s` silencieux, `-f` code d'erreur si la réponse est 4xx/5xx, `--max-time 2` abandon après 2 s, `-o /dev/null` jette la page. Il teste le nginx **local**, pas la VIP.

## nginx

| Directive | Rôle |
|---|---|
| `listen 80 default_server` / `server_name _` | Répond à toutes les requêtes sur le port 80, y compris sur la VIP |
| `root` / `index` | Dossier servi et page par défaut |
| `add_header X-Served-By $hostname always` | Indique quel nœud répond, même sur une erreur |
| `location /health` + `return 200 "ok\n"` | Point de santé ; `access_log off` pour ne pas remplir les journaux |
| `location /uploads/` + `autoindex on` | Liste les fichiers déposés |

## Répartiteur (bonus)

| Directive | Rôle |
|---|---|
| `upstream` | Groupe n1 + n2, utilisés à tour de rôle |
| `max_fails=2 fail_timeout=5s` | Après 2 échecs en 5 s, le serveur est écarté 5 s |
| `proxy_pass` / `proxy_set_header Host` | Transmet la requête au groupe, avec le nom d'hôte d'origine |
| `proxy_next_upstream error timeout http_502 http_503` | Rejoue la requête sur l'autre serveur en cas d'échec |
