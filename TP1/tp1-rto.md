# TP1 — Mesures d'indisponibilité (RTO)

J'ai mesuré depuis adm avec `watch-vip.sh` (une requête sur la VIP toutes les 0,5 s ; `000` = pas de réponse). Journaux dans `preuves/`.

| Panne | Sondes en échec | Coupure (dernier 200 → premier 200) | RTO |
|---|---|---|---|
| 3.1 Service (`systemctl stop nginx` sur n1) | 11 | 10:23:42.955 → 10:23:49.209 | **≈ 6 s** |
| 3.2 Serveur (`VBoxManage controlvm oreade-n1 poweroff`) | 3 | 10:24:18.753 → 10:24:22.039 | **≈ 3 s** |

Je reste sous les 10 s exigés. Quand j'ai refait les pannes pour les captures, j'ai obtenu ≈ 5,7 s et ≈ 4,2 s : le même ordre de grandeur.

## 3.1 — Panne de service

Journal keepalived de n1 :

```
10:23:45.850 VRRP_Script(chk_oreade) failed (exited with status 7)
10:23:45.850 (VI_OREADE) Changing effective priority from 150 to 90
10:23:48.867 (VI_OREADE) Entering BACKUP STATE
```

- **Ce qui fait perdre la VIP à n1 :** le `track_script chk_oreade`. Après 2 échecs du script (`fall 2`, un essai toutes les 2 s), `weight -60` fait passer n1 de 150 à **90**.
- **Pourquoi 90 < 100 compte :** le nœud de plus haute priorité devient MASTER. n2 (100) prend donc la VIP.
- **Avec `weight -20` :** n1 tomberait à 130, toujours au-dessus de 100. Il garderait la VIP avec nginx mort : panne totale. Il faut |weight| > 150 − 100.

## 3.2 — Panne brutale

Ici, aucun script à attendre : n1 n'envoie plus d'annonces, et n2 prend la main après 3 × `advert_int` + un petit délai, soit ≈ 3,6 s.

**Pourquoi c'est plus rapide qu'en 3.1 :** en 3.1, il faut d'abord que le script échoue deux fois (jusqu'à 4 s), puis que n2 attende son propre délai. En 3.2, seule l'expiration des annonces compte.

## Retour de n1 : préemption

Quand j'ai rallumé n1, il a repris la VIP à n2 environ 3 s après son démarrage, alors que n2 marchait très bien. C'est la **préemption** : un second basculement inutile, qui coupe les connexions en cours. La contre-mesure est **`nopreempt`** (avec `state BACKUP` sur les deux nœuds).
