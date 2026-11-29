# NIGHTSHIFT · Réseau local

## Rouler à deux

1. Lance la même version de NIGHTSHIFT sur les deux PC et choisis ta voiture dans le showroom.
2. Sur le premier PC, ouvre **Réseau local**, puis **Héberger**. Le salon affiche l’adresse locale à communiquer à l’invité.
3. Sur le second PC, ouvre **Réseau local**, saisis l’adresse du premier PC et clique sur **Rejoindre**. Pour essayer avec deux fenêtres sur le même PC, utilise `127.0.0.1`.
4. Quand les deux joueurs sont connectés, l’hôte clique sur **Prendre le volant**. Les deux voitures démarrent côte à côte sur la route de Yokohama.
5. En conduite, **Pause → Quitter la session réseau** ferme la session. L’autre joueur revient au showroom.

La connexion utilise le port UDP **27888**. Sur deux PC, utilise le même réseau local et autorise NIGHTSHIFT sur le réseau privé si Windows affiche sa demande de pare-feu.

## Comportement en session

La session accueille un hôte et un invité en conduite libre. Chacun pilote sa propre voiture. Les voitures des joueurs traversent les contacts entre elles. Le trafic, les poursuites et la validation des records sont réservés aux courses solo. Les feux visibles à distance incluent les stops, les pleins phares, les clignotants et, sur la Golf, les feux de recul et antibrouillard. L’hôte lance la session et la connexion est directe.

## Scripts Godot

- `lan_session.gd` ouvre et ferme le `ENetMultiplayerPeer`, vérifie la version de protocole, annonce le modèle choisi et déclenche le départ. Les états lumineux transitent de façon fiable dès qu’ils changent. Les positions, orientations, vitesses et entrées de braquage sont envoyées environ 20 fois par seconde sur un flux ordonné sans retransmission.
- `remote_lan_car.gd` instancie le modèle distant, interpole les positions avec un tampon d’environ 90 ms et utilise les mêmes modules visuels de feux que la voiture locale.
- `main.gd` relie la session à la scène jouable, à la physique du joueur, aux commandes et aux fenêtres du showroom. `lan_ui.gd` présente les actions et les états de connexion.
- `tests/lan_qa.gd` vérifie le protocole et les feux en boucle locale. `tests/lan_drive_qa.gd` fait rouler les deux instances du jeu avec `--lan-qa-host` sur l’une et `--lan-qa-client` sur l’autre.

[Documentation Godot 4.7 sur le multijoueur haut niveau](https://docs.godotengine.org/en/4.7/tutorials/networking/high_level_multiplayer.html)
