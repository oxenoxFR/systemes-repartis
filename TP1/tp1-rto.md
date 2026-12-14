# TP1 — Mesures d'indisponibilité (RTO)

Sonde : `/home/oreade/watch-vip.sh` lancé sur **adm** ; une requête `GET /health` sur la VIP toutes les 0,5 s (`000` = pas de réponse, `--max-time 0.4` = on abandonne au bout de 0,4 s).
Journaux complets : `tp1-bascule-service.log`, `tp1-bascule-serveur.log`, `tp1-preemption.log`.

## Résumé

| Scénario | Sondes en échec (`grep -c ' 000'`) | Interruption réelle (horodatage) | RTO retenu |
|---|---|---|---|
| 3.1 Panne de service (`systemctl stop nginx` sur n1) | 11 (× 0,5 s ≈ 5,5 s) | dernier 200 à 10:23:42.955 → premier 200 à 10:23:49.209 | **≈ 6 s** |
| 3.2 Panne brutale (`VBoxManage controlvm oreade-n1 poweroff`) | 3 | dernier 200 à 10:24:18.753 → premier 200 à 10:24:22.039 | **≈ 3 s** |

Les deux scénarios restent sous les 10 s exigés.

**Deuxième série, celle des captures** (`captures/04-…` et `captures/05-…`, faites à 12:51 et 12:53) :
- panne de service : 10 sondes en échec, du dernier 200 à 12:51:01.061 au premier 200 à 12:51:06.777, soit **≈ 5,7 s** ;
- panne brutale : 4 sondes en échec, du dernier 200 à 12:53:35.505 au premier 200 à 12:53:39.706, soit **≈ 4,2 s**.

Les valeurs bougent d'une série à l'autre parce que la panne ne tombe pas au même moment du cycle de sonde (`interval 2`) ni du cycle d'annonces. L'ordre de grandeur reste le même : environ 6 s pour la panne de service, 3 à 4 s pour la panne brutale.

> Pourquoi « × 0,5 » sous-estime ici : une sonde qui échoue attend son délai maximal (0,4 s) avant de dormir 0,5 s. En panne, les sondes sont donc espacées de 0,9 s environ. L'écart entre le dernier et le premier `200` est plus fiable.

## 3.1 — Panne du service : le processus meurt, le serveur vit

Extrait du journal keepalived de n1 :

```
10:23:43.850 Script `chk_oreade` now returning 7          <- curl : code 7 = connexion refusée
10:23:45.850 VRRP_Script(chk_oreade) failed (exited with status 7)
10:23:45.850 (VI_OREADE) Changing effective priority from 150 to 90
10:23:48.867 Master received advert from 192.168.56.12 with higher priority 100, ours 90
10:23:48.867 (VI_OREADE) Entering BACKUP STATE
```

**Quel élément a fait perdre la VIP à n1 ?** C'est le bloc `track_script { chk_oreade }`, qui relie le `vrrp_script` à l'instance VRRP. Le script `chk_oreade.sh` appelle `http://127.0.0.1/health` :
- `interval 2` : il est lancé toutes les 2 s ;
- `fall 2` : il faut 2 échecs d'affilée pour déclarer le service KO ;
- quand c'est le cas, `weight -60` retire 60 à la priorité de n1 : 150 − 60 = **90**.

**Pourquoi 90 < 100 compte :** VRRP élit le nœud de plus haute priorité. Avec 90, n1 n'est plus le meilleur candidat, n2 (100) devient MASTER et prend la VIP avec un ARP gratuit.

**Avec `weight -20` :** 150 − 20 = 130, ce qui reste supérieur à 100. n1 garderait la VIP alors que nginx est mort, et les clients prendraient des « connexion refusée » jusqu'à une intervention humaine. Règle à retenir : il faut |weight| > priorité MASTER − priorité BACKUP (ici > 50).

**Décomposition des ≈ 6 s :**
- détection par le script : jusqu'à `interval × fall` = 2 × 2 = 4 s ;
- n2 n'agit pas dès les annonces à priorité 90 : il ignore les annonces de priorité plus basse et attend que son *Master_Down_Interval* expire (≈ 3,6 s, voir 3.2) ;
- ARP gratuit et première sonde réussie.

## 3.2 — Panne brutale du serveur

Extrait du journal keepalived de n2 :

```
10:24:21.899 (VI_OREADE) Entering MASTER STATE
```

Ici il n'y a pas de script à attendre : n1 ne peut plus rien dire, ses annonces s'arrêtent net. n2 attend le **Master_Down_Interval** de VRRPv3 (RFC 5798) :

`3 × advert_int + skew` avec `skew = (256 − priorité) / 256 × advert_int` = 3 × 1 + (256 − 100)/256 ≈ **3,6 s**

**Explication de l'écart (6 s contre 3 s) :** la panne de service est détectée *localement* par un script lent (interval 2 × fall 2), puis il faut encore attendre le timer de n2. La panne serveur n'est détectée que par l'*expiration des annonces VRRP* (advert_int × 3), qui est plus rapide ici. Pour réduire le cas 3.1, on peut baisser `interval` ou `fall`, au prix de plus de faux positifs.

> À noter : l'horloge du portable hôte et celle des VM n'étaient pas synchronisées (environ 37 s d'écart). C'est l'illusion « horloge commune » du cours ; tous les horodatages ci-dessus viennent donc des VM.

## Retour de n1 : préemption

Au redémarrage de n1 (`VBoxManage startvm "oreade-n1" --type headless`) :

```
10:25:03.996 (VI_OREADE) Entering BACKUP STATE (init)
10:25:04.061 VRRP_Script(chk_oreade) succeeded
10:25:07.413 (VI_OREADE) Entering MASTER STATE
```

n1 (150) reprend la VIP à n2 (100) alors que n2 fonctionnait parfaitement : c'est la **préemption VRRP**, qui provoque un **second basculement inutile** (un « flapping » de la VIP). Ici la sonde n'a vu aucun échec (`tp1-preemption.log` : 53 × n2 puis 35 × n1), mais les connexions TCP en cours sur n2 sont coupées et un n1 encore instable peut faire des allers-retours.

**Contre-mesure :** `nopreempt`. Il faut la placer dans `vrrp_instance` et mettre `state BACKUP` sur **les deux** nœuds, sinon elle est ignorée. On peut aussi utiliser `preempt_delay 300` pour retarder la reprise. La VIP reste alors sur le nœud qui marche, et on la rend à n1 à la main dans une fenêtre de maintenance.
