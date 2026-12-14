# TP1 — Mesures d'indisponibilité (RTO)

Pour mesurer, j'ai lancé la sonde `/home/oreade/watch-vip.sh` sur **adm**. Elle envoie une requête `GET /health` à la VIP toutes les 0,5 s et affiche `000` quand rien ne répond (`--max-time 0.4` : j'abandonne la requête au bout de 0,4 s).
J'ai gardé les journaux complets : `preuves/tp1-bascule-service.log`, `preuves/tp1-bascule-serveur.log`, `preuves/tp1-preemption.log`.

## Résumé

| Scénario | Sondes en échec (`grep -c ' 000'`) | Interruption réelle (horodatage) | RTO retenu |
|---|---|---|---|
| 3.1 Panne de service (`systemctl stop nginx` sur n1) | 11 (× 0,5 s ≈ 5,5 s) | dernier 200 à 10:23:42.955 → premier 200 à 10:23:49.209 | **≈ 6 s** |
| 3.2 Panne brutale (`VBoxManage controlvm oreade-n1 poweroff`) | 3 | dernier 200 à 10:24:18.753 → premier 200 à 10:24:22.039 | **≈ 3 s** |

Dans les deux cas, je reste sous les 10 s exigés.

J'ai refait les deux pannes pour les captures (`captures/04-…` à 12:51 et `captures/05-…` à 12:53) :
- panne de service : 10 sondes en échec, du dernier 200 à 12:51:01.061 au premier 200 à 12:51:06.777, soit **≈ 5,7 s** ;
- panne brutale : 4 sondes en échec, du dernier 200 à 12:53:35.505 au premier 200 à 12:53:39.706, soit **≈ 4,2 s**.

Les valeurs bougent d'une série à l'autre parce que la panne ne tombe pas au même moment du cycle de sonde (`interval 2`) ni du cycle d'annonces. L'ordre de grandeur reste le même : environ 6 s pour la panne de service, 3 à 4 s pour la panne brutale.

> J'ai remarqué que « nombre d'échecs × 0,5 » sous-estime la coupure : une sonde qui échoue attend son délai maximal (0,4 s) avant de dormir 0,5 s. Pendant la panne, mes sondes étaient donc espacées d'environ 0,9 s. Je me fie plutôt à l'écart entre le dernier et le premier `200`.

## 3.1 — Panne du service : le processus meurt, le serveur vit

J'ai arrêté nginx sur n1 pendant que la sonde tournait. Voici ce que j'ai relevé dans le journal keepalived de n1 :

```
10:23:43.850 Script `chk_oreade` now returning 7          <- curl : code 7 = connexion refusée
10:23:45.850 VRRP_Script(chk_oreade) failed (exited with status 7)
10:23:45.850 (VI_OREADE) Changing effective priority from 150 to 90
10:23:48.867 Master received advert from 192.168.56.12 with higher priority 100, ours 90
10:23:48.867 (VI_OREADE) Entering BACKUP STATE
```

**Quel élément a fait perdre la VIP à n1 ?** C'est le bloc `track_script { chk_oreade }`, qui relie la sonde `vrrp_script` à l'instance VRRP. Mon script `chk_oreade.sh` appelle `http://127.0.0.1/health` :
- `interval 2` : il est lancé toutes les 2 s ;
- `fall 2` : il faut 2 échecs d'affilée pour que le service soit déclaré KO ;
- à ce moment-là, `weight -60` retire 60 à la priorité de n1 : 150 − 60 = **90**.

**Pourquoi 90 < 100 compte :** VRRP élit le nœud de plus haute priorité. À 90, n1 n'est plus le meilleur candidat : n2 (100) devient MASTER et prend la VIP en envoyant un ARP gratuit.

**Avec `weight -20` :** 150 − 20 = 130, toujours au-dessus de 100. n1 aurait gardé la VIP avec nginx mort, et les clients auraient reçu des « connexion refusée » jusqu'à ce que j'intervienne. J'en retiens la règle : il faut |weight| > priorité MASTER − priorité BACKUP, ici plus de 50.

**D'où viennent les ≈ 6 s :**
- la détection par le script : jusqu'à `interval × fall` = 2 × 2 = 4 s ;
- ensuite, n2 n'agit pas dès qu'il reçoit les annonces à priorité 90 : il ignore les annonces de priorité plus basse et attend que son *Master_Down_Interval* expire (≈ 3,6 s, voir 3.2) ;
- enfin l'ARP gratuit et la première sonde réussie.

## 3.2 — Panne brutale du serveur

J'ai coupé le courant de n1 depuis mon PC. Voici ce que j'ai relevé dans le journal keepalived de n2 :

```
10:24:21.899 (VI_OREADE) Entering MASTER STATE
```

Ici, il n'y a pas de script à attendre : n1 ne peut plus rien dire, ses annonces s'arrêtent net. n2 attend le **Master_Down_Interval** de VRRPv3 (RFC 5798) :

`3 × advert_int + skew` avec `skew = (256 − priorité) / 256 × advert_int` = 3 × 1 + (256 − 100)/256 ≈ **3,6 s**

**Comment j'explique l'écart (6 s contre 3 s) :** la panne de service est détectée *localement* par un script lent (interval 2 × fall 2), puis il faut encore attendre le délai de n2. La panne du serveur n'est détectée que par l'*expiration des annonces VRRP* (advert_int × 3), qui est plus rapide ici. Pour accélérer le cas 3.1, je pourrais baisser `interval` ou `fall`, au prix de plus de fausses alertes.

> J'ai aussi constaté que l'horloge de mon PC et celle des VM avaient environ 37 s d'écart. C'est l'illusion de l'« horloge commune » vue en cours. J'ai donc pris tous mes horodatages sur les VM.

## Retour de n1 : préemption

J'ai redémarré n1 (`VBoxManage startvm "oreade-n1" --type headless`) et j'ai relevé dans son journal :

```
10:25:03.996 (VI_OREADE) Entering BACKUP STATE (init)
10:25:04.061 VRRP_Script(chk_oreade) succeeded
10:25:07.413 (VI_OREADE) Entering MASTER STATE
```

n1 (150) reprend la VIP à n2 (100) alors que n2 fonctionnait parfaitement. C'est la **préemption VRRP** : elle provoque un **second basculement inutile** (la VIP fait un aller-retour, on parle de « flapping »). Ma sonde n'a vu aucun échec cette fois (`tp1-preemption.log` : 53 réponses de n2 puis 35 de n1). Mais les connexions TCP en cours sur n2 sont coupées, et un n1 encore instable pourrait faire des allers-retours en boucle.

**La contre-mesure est `nopreempt`.** Je dois la placer dans `vrrp_instance` et mettre `state BACKUP` sur **les deux** nœuds, sinon elle est ignorée. Je peux aussi utiliser `preempt_delay 300` pour retarder la reprise de 300 s. La VIP reste alors sur le nœud qui marche, et je la rends à n1 à la main pendant une fenêtre de maintenance.
