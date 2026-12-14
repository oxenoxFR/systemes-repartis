# TP1 — Explication des directives

J'explique ici chaque directive des fichiers que j'ai déployés, ligne par ligne.

## keepalived.conf (n1 et n2)

| Directive | Valeur | Rôle |
|---|---|---|
| `global_defs { … }` | — | Bloc des réglages globaux du démon keepalived |
| `enable_script_security` | — | Refuse d'exécuter un script modifiable par un utilisateur non root, pour qu'on ne puisse pas lui faire lancer du code arbitraire en root |
| `script_user root` | root | Utilisateur sous lequel les scripts de contrôle sont exécutés |
| `router_id` | `n1` / `n2` | Nom du nœud, utilisé dans les journaux. **Diffère entre les deux nœuds** |
| `vrrp_script chk_oreade { … }` | — | Déclare une sonde de santé nommée `chk_oreade` |
| `script` | `/usr/local/bin/chk_oreade.sh` | Commande lancée ; code retour 0 = OK, autre = échec |
| `interval` | `2` | Lance le script toutes les 2 secondes |
| `timeout` | `3` | Si le script n'a pas répondu au bout de 3 s, c'est un échec |
| `fall` | `2` | Il faut 2 échecs **consécutifs** pour déclarer le service KO (évite de basculer sur un incident isolé) |
| `rise` | `2` | Il faut 2 succès consécutifs pour le déclarer OK de nouveau |
| `weight` | `-60` | Quand le script est KO, ajoute −60 à la priorité du nœud : 150 → 90, ce qui passe sous les 100 de n2 |
| `vrrp_instance VI_OREADE { … }` | — | Une instance VRRP, c'est-à-dire un groupe de nœuds qui se partagent une VIP |
| `state` | `MASTER` / `BACKUP` | État au démarrage. La priorité décide ensuite qui est vraiment MASTER. **Diffère entre les deux nœuds** |
| `interface` | `enp0s8` | Carte réseau qui envoie et reçoit les annonces VRRP (carte host-only 192.168.56.0/24) |
| `virtual_router_id` | `51` | Numéro du groupe VRRP (1 à 255). **Doit être identique** sur les deux nœuds, sinon ils ne se reconnaissent pas. Il sert aussi à construire la MAC virtuelle `00:00:5e:00:01:33` (51 = 0x33) |
| `priority` | `150` / `100` | Priorité VRRP (1 à 254) : la plus haute devient MASTER. **Diffère entre les deux nœuds** |
| `advert_int` | `1` | Le MASTER envoie une annonce par seconde. Sans annonce pendant environ 3 × advert_int, le BACKUP prend la main |
| `authentication { … }` | — | Authentification des annonces |
| `auth_type` | `PASS` | Simple mot de passe en clair dans le paquet. Ça évite les mélanges accidentels entre groupes, mais ce n'est **pas** une vraie sécurité (lisible avec tcpdump) |
| `auth_pass` | `Oreade26` | Le mot de passe (8 caractères maximum). **Doit être identique** sur les deux nœuds |
| `virtual_ipaddress { … }` | `192.168.56.100/24 dev enp0s8` | La VIP : ajoutée sur `enp0s8` du MASTER, retirée sur le BACKUP |
| `track_script { chk_oreade }` | — | Relie la sonde à l'instance. Sans cette ligne, le script tournerait mais n'influencerait pas la priorité |

## Script de santé `/usr/local/bin/chk_oreade.sh`

```
curl -sf --max-time 2 -o /dev/null http://127.0.0.1/health
```

- `-s` (silent) : pas de barre de progression ni de messages.
- `-f` (fail) : renvoie un code d'erreur (22) si le serveur répond 4xx ou 5xx, au lieu de 0.
- `--max-time 2` : abandonne au bout de 2 s, ce qui reste sous le `timeout 3` de keepalived.
- `-o /dev/null` : jette le corps de la réponse.
- `127.0.0.1` : teste le service **local**, pas la VIP.
- Droits `root:root 755` : imposés par `enable_script_security` (le script ne doit pas être modifiable par un autre utilisateur).

## Site nginx `/etc/nginx/sites-available/oreade`

| Directive | Rôle |
|---|---|
| `listen 80 default_server` | Écoute sur le port 80 ; ce site répond à toute requête qui ne correspond à aucun autre site (donc aussi à la VIP) |
| `server_name _` | Nom « joker » qui ne correspond à rien, classique avec `default_server` |
| `root /var/www/oreade` | Dossier des fichiers servis |
| `index index.html` | Fichier renvoyé quand on demande `/` |
| `add_header X-Served-By $hostname always` | Ajoute l'en-tête `X-Served-By: n1` (ou `n2`) à toutes les réponses, **y compris les erreurs** (`always`). C'est ce qui permet de voir qui répond derrière la VIP |
| `location /health { … }` | Point de santé consommé par les sondes |
| `access_log off` | Ne journalise pas les sondes, sinon le journal serait rempli toutes les 2 s |
| `default_type text/plain` | Type MIME de la réponse |
| `return 200 "ok\n"` | Répond directement `ok` avec le code 200, sans lire de fichier |
| `location /uploads/ { autoindex on; }` | Affiche la liste des fichiers du dossier (utilisé pour montrer la perte d'un upload) |

Les commandes que j'ai utilisées avec :
- `nginx -t` : teste la syntaxe de la configuration avant de recharger.
- `systemctl enable --now nginx` : active nginx au démarrage (`enable`) et le démarre tout de suite (`--now`).

## Répartiteur (bonus) `/etc/nginx/sites-available/oreade-lb`

| Directive | Rôle |
|---|---|
| `upstream oreade_back { … }` | Groupe de serveurs cibles, en round-robin par défaut (n1, n2, n1…) |
| `max_fails=2 fail_timeout=5s` | Après 2 échecs en 5 s, le serveur est écarté pendant 5 s |
| `listen 8080` | Le répartiteur écoute sur adm:8080 |
| `proxy_pass http://oreade_back` | Transmet la requête au groupe |
| `proxy_set_header Host $host` | Transmet le nom d'hôte demandé par le client |
| `proxy_next_upstream error timeout http_502 http_503` | Si un serveur renvoie une erreur, un délai dépassé, 502 ou 503, la requête est rejouée sur le suivant : le client ne voit pas la panne |
