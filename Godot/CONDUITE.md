# Conduite 0.5.0 — Windows

La demande : la voiture paraissait trop lourde et trop difficile à rattraper entre deux changements de voie.

## Nouveau comportement

La direction réagit plus vite. En maintenant gauche ou droite, le joueur demande un petit angle par rapport à la route, modulé par la vitesse. En relâchant, un contrôleur ramène progressivement le cap dans l'axe de la route. La voiture reste libre de sa position latérale ; aucune voie n'est sélectionnée ou imposée. À très basse vitesse, le guidage laisse place à la direction directe.

Le contrôleur braque réellement les roues avant ; il n'écrit ni la position ni la vitesse du véhicule. Les quatre pneus conservent leurs limites d'adhérence combinée. L'inertie de lacet de jeu vaut 82 % de l'estimation précédente, sans changer la masse ni le poids. La réponse des pneus et de l'accélérateur est plus rapide. Le roulis visuel diminue et s'amortit plus vite.

Lors d'une forte glissade, le guidage tient compte de l'angle entre la vitesse et la carrosserie ; une baisse temporaire de couple libère de l'adhérence sur les roues motrices. Ce guidage est indépendant du commutateur ABS et antipatinage. Les propriétés handling_assist_enabled et road_heading sont dans vehicle_physics.gd ; main.gd fournit le cap local de la route.

Ce réglage vise une conduite accessible pour le slalom. Les valeurs d'inertie et la réponse des pneus sont des choix de jeu, sans prétention de calibration complète d'une voiture réelle.

## Essais effectués

Trois voitures, à 100, 160 et 220 km/h : commande de direction de 0,5 s, relâchement de 2 s, contre-braquage, symétrie gauche/droite et absence de recentrage latéral. Toutes repassent dans l'axe et répondent au contre-braquage.

Sur la Skyline, au départ à 160 km/h, le déplacement latéral durant les 2 secondes suivant le relâchement passe de 8,14 m à 1,65 m. Comparaison numérique identique : 0,5 s de direction complète, accélérateur à 30 %, sol plat, puis 2 s sans direction. Ce n'est pas une mesure d'une voiture réelle.

- Tests du modèle : accélération, freinage, charges, adhérence réduite, équilibre des efforts, stabilité aléatoire et cadence d'appel 30/60/120 Hz, sur les trois modèles.
- Parcours complet avec commandes numériques simulées : trois voitures, cible 140 km/h, sans contact avec les barrières.
- Test sévère à cible 216 km/h : parcours terminé sur les trois voitures depuis deux positions latérales. Quelques frottements de barrière au bord extérieur dans les virages ; le guidage ne supprime pas la limite d'adhérence.
- Pause, redémarrage, collisions avec trafic et barrières, 7 cas de collision SAT et transitions du lobby validés.

Les tests mesurent la cohérence et les régressions. Le ressenti final reste à apprécier au clavier sur le PC du joueur.

## Relancer les vérifications

Depuis le dossier contenant project.godot, avec le chemin de son exécutable Godot :

    godot --headless --path . --script res://tests/handling_tests.gd
    godot --headless --path . --script res://tests/vehicle_physics_tests.gd
    godot --headless --path . --script res://tests/handling_road_qa.gd
    godot --headless --path . --script res://tests/handling_road_qa.gd -- --stress
    godot --headless --path . --script res://tests/physics_sat_qa.gd
    godot --headless --path . --script res://tests/lobby_qa.gd


## Mise à jour 0.10.0

Nouveau réglage de direction : réponse plus vive, inertie de lacet de jeu à 71 % du paramètre du profil, guidage plus réactif et vitesse latérale visée de 5,6 m/s sous commande maintenue. Masse et coefficient d'adhérence conservés. Les chiffres et réglages précédents ci-dessus sont historiques. Lire ROUTE-VIVANTE.md pour la comparaison Golf à 160 km/h, les nouveaux ressorts d'animation et la validation sur les quatre voitures. Le son approuvé reste inchangé.
