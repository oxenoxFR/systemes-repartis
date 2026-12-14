# TP1 — Ce que la redondance keepalived/VRRP ne sait pas faire

Preuves brutes : `tp1-perte-upload.txt`, `tp1-preuves-limites.txt`, `tp1-rto.md`, `tp1-preemption.log`.

| Limite constatée | Preuve obtenue (commande/observation) | Exigence pour le TP2 |
|---|---|---|
| L'état applicatif n'est pas répliqué | Fichier `export-flotte-2026-10.csv` déposé dans `/var/www/oreade/uploads/` sur n1 et visible via la VIP. Après `systemctl stop nginx` sur n1, `curl -sI` renvoie `X-Served-By: n2`, `/uploads/` est vide et le fichier donne **404**. | Stockage partagé ou répliqué (DRBD, NFS, GlusterFS…) géré par le cluster comme une **ressource** : monté uniquement sur le nœud actif. |
| Rien ne garantit l'ordre « VIP après service » | `systemctl show keepalived -p After -p Requires` : aucune dépendance vers nginx. Pendant la détection (2 × 2 s), n1 a gardé la VIP avec nginx arrêté : 11 sondes `000` en 3.1. | **Contraintes d'ordre et de colocation** entre ressources (stockage → nginx → VIP, sur le même nœud), démarrées et arrêtées dans cet ordre. |
| Aucune notion de quorum : un lien coupé → deux maîtres | Les annonces VRRP sont bloquées sur n2 (`nft … ip protocol vrrp drop`). Résultat : `ip -4 -br addr` montre **192.168.56.100 sur n1 ET sur n2**, et le journal de n2 indique « Entering MASTER STATE » (split-brain). | **Quorum** (vote à la majorité, ≥ 3 votants ou un arbitre de type qdevice) et **fencing/STONITH** pour isoler le nœud perdu avant de démarrer ailleurs. |
| La préemption fait basculer le service inutilement | Au retour de n1 après le `poweroff`, son journal affiche « Entering MASTER STATE » 3 s après le boot : la VIP quitte n2, qui était sain (`tp1-preemption.log` : n2 puis n1). | Notion de **stickiness** : une ressource reste là où elle tourne. Retour vers le nœud préféré uniquement sur décision explicite. |
| Aucun compteur d'échec, aucune politique de retentative | Après `systemctl start nginx`, n1 récupère immédiatement sa priorité (`rise 2`) et la VIP. Le journal ne garde aucun historique des échecs, et rien n'essaie de relancer nginx sur place. Un service instable ferait faire des allers-retours à la VIP sans fin. | **Monitor + restart local**, **failcount** et **migration-threshold** (après N échecs, on migre et on bannit le nœud), puis **failure-timeout** pour remettre le compteur à zéro. |

Ces cinq exigences décrivent un gestionnaire de ressources de cluster : **Pacemaker** (ressources, contraintes, failcount, stickiness) sur **Corosync** (appartenance au cluster, quorum), c'est-à-dire le programme du Jour 2.
