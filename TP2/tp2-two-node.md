# TP2 — La directive `two_node: 1`

```
quorum {
    provider: corosync_votequorum
    two_node: 1
}
```

**Ce qu'elle change au calcul du quorum.** Normalement, le quorum est la majorité stricte : ⌊N/2⌋ + 1. Avec 2 nœuds, cela fait 2 votes : si un nœud tombe, le survivant n'a plus qu'1 vote, il perd le quorum et arrête tout. Le cluster serait donc *moins* disponible qu'un serveur seul. Avec `two_node: 1`, votequorum fixe le quorum à **1** : un nœud seul reste « quorate ». `corosync-quorumtool -s` le montre bien :

```
Expected votes:   2
Quorum:           1
Flags:            2Node Quorate WaitForAll
```

`two_node` active aussi automatiquement **`wait_for_all`** : au démarrage à froid, un nœud n'obtient le quorum qu'après avoir vu l'autre au moins une fois. Ça empêche un nœud qui redémarre seul de prendre les ressources dans son coin.

**Pourquoi c'est nécessaire.** Sans elle, la perte d'un des deux nœuds arrête le service. Je l'ai vérifié à la mission 3.3 : n2 éteint, n1 est resté en `partition with quorum` et a repris le groupe en ≈ 7 s.

**Pourquoi c'est dangereux.** Si c'est le *lien* qui est coupé et pas un nœud, chaque côté a 1 vote, donc chacun garde le quorum. Le quorum ne départage plus rien, et les deux nœuds démarrent la VIP et nginx : c'est un **split-brain**. Avec `two_node`, seul le **fencing** peut trancher : le premier nœud qui éteint l'autre gagne. Or dans ce lab, j'ai `stonith-enabled=false` (et `no-quorum-policy=ignore`) : rien ne protège contre ce cas. La vraie solution est un 3ᵉ vote (**qdevice**), prévu au TP5.
