# Cycle Jour / Nuit

Le cycle naturel dure **4 min 30**. Il ne dépend pas de la vitesse ou de la position du véhicule. Une même seed initialise une même position du soleil et la même phase de départ. Le menu garde son éclairage de présentation.

- En solo, la pause fige l’heure. En LAN, le temps du monde de l’hôte continue, y compris si un joueur ouvre son menu. Les clients reçoivent l’heure de l’hôte à l’entrée et se recalent en douceur. Cette version nécessite le même protocole LAN sur tous les joueurs.
- Le ciel, le brouillard, l’océan et les deux directions lumineuses évoluent sur le même état. L’éclairage d’ambiance garde les routes lisibles de nuit.
- L’allumage des phares, des feux de position, des fenêtres et des enseignes s’effectue au crépuscule. Les feux de sécurité, freins, clignotants, reculs et appels de phares gardent leur fonctionnement quel que soit le moment de la journée.
- Les matériaux réutilisent une intensité commune d’éclairage et la radiance statique du ciel ne se recalcule pas à chaque image. Les luminaires du trafic suivent le cycle sans projeteurs supplémentaires. Un tronçon réutilisé hérite directement de l’heure de la partie.

La vidéo de validation accélère uniquement l'horloge de la prise de vues. En jouant, le cycle garde sa période normale.
