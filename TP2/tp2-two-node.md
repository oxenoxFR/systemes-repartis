# TP2 — `two_node: 1`

**Effet sur le quorum.** Normalement, quorum = ⌊N/2⌋ + 1, soit 2 votes sur 2 nœuds : si un nœud tombe, le survivant perd le quorum et tout s'arrête. Avec `two_node: 1`, le quorum passe à **1** (`corosync-quorumtool -s` : `Quorum: 1`, `Flags: 2Node Quorate WaitForAll`). L'option active aussi `wait_for_all` : au démarrage à froid, un nœud doit avoir vu l'autre une fois avant d'obtenir le quorum.

**Nécessaire :** sans elle, la perte d'un nœud arrête le service. En 3.3, n1 seul est resté `partition with quorum` et a repris le groupe en ≈ 7 s.

**Dangereuse :** si c'est le *lien* qui est coupé, chaque nœud a 1 vote, donc chacun garde le quorum et démarre la VIP : **split-brain**. Seul le fencing peut alors trancher, or il est désactivé ici (`stonith-enabled=false`). La vraie solution est un 3ᵉ vote (qdevice), prévu au TP5.
