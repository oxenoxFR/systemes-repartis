# TP1 — Limites de keepalived/VRRP

| Limite constatée | Preuve obtenue | Exigence pour le TP2 |
|---|---|---|
| L'état applicatif n'est pas répliqué | J'ai déposé un fichier dans `/uploads/` sur n1, puis arrêté nginx : sur n2, le fichier donne **404** (capture 07) | Stockage partagé ou répliqué |
| Rien ne garantit l'ordre « VIP après service » | `systemctl show keepalived` : aucune dépendance vers nginx ; n1 a gardé la VIP environ 4 s avec nginx mort | Contraintes d'ordre et de colocation |
| Pas de quorum : un lien coupé → deux maîtres | J'ai bloqué le VRRP sur n2 avec nftables : la VIP était **sur n1 et n2 en même temps** (capture 08) | Quorum (3 votants) + fencing/STONITH |
| La préemption bascule inutilement | Au retour de n1, la VIP a quitté n2 qui était sain (capture 06) | Stickiness (la ressource reste où elle tourne) |
| Aucun compteur d'échecs ni politique de reprise | Le journal ne garde aucun historique ; un nginx instable ferait osciller la VIP | failcount + migration-threshold |

Ces exigences correspondent à **Pacemaker + Corosync**, le programme du Jour 2.
