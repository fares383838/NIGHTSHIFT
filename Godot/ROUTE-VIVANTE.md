# NIGHTSHIFT 0.10.0 — conduite et route vivantes, Windows

## Direction plus légère

La direction prend ses appuis plus vite, avec une réponse de braquage plus rapide, une inertie de lacet réduite et un contre-braquage plus immédiat. La vitesse latérale demandée sous une direction maintenue augmente de 4,8 à 5,6 m/s. Au relâchement, le guidage retrouve le cap de la route, sans choisir ni recentrer une voie. Le poids réel configuré et les limites d'adhérence combinée des quatre pneus sont conservés. La réponse d'accélérateur est légèrement plus directe.

Comparaison numérique Golf à 160 km/h, commande complète et accélérateur à 30 % sur sol plat : déplacement latéral à 250 ms de 0,0665 m en 0.9 à 0,0795 m en 0.10 ; le premier mètre latéral est atteint en 0,692 s au lieu de 0,725 s. Il s'agit d'une comparaison de jeu reproductible, pas d'une mesure automobile réelle. Le ressenti final reste à apprécier au clavier.

## Animations de conduite

- Plongée au freinage et cabrage à l'accélération, avec amortissement à ressort plutôt qu'un simple fondu.
- Roulis selon l'accélération latérale, retour amorti et changement d'appui au contre-braquage.
- Petit mouvement de carrosserie au passage réel d'un rapport, particulièrement visible avec la DSG.
- Mouvement indépendant des quatre roues sur les joints de chaussée, variation légère de carrossage selon leur charge.
- Réaction du châssis et de la caméra aux contacts ; les effets ne modifient pas les impulsions de collision.
- Feux de freinage progressifs ; roues, disques et braquage restent animés.
- Caméra proche légèrement rapprochée, recul sous accélération, mouvement vertical filtré et inclinaison très limitée dans les virages.
- Traces de pneus lors des fortes glissades ; poussière légère sur l'accotement ; étincelles brèves lors des contacts à vitesse suffisante.

La suspension et les irrégularités sont une représentation visuelle alimentée par les efforts du modèle et les emplacements des joints : le calcul principal reste plan, avec pente de route. Cette version ne simule pas les sauts ni un châssis libre à six degrés de liberté. L'animation ne réécrit pas les positions ou vitesses de la physique.

## Route et trafic

1 602 plots réfléchissants, 204 avaloirs avec grilles, 9 bornes SOS avec armoires techniques, 33 panneaux de courbe et 12 positions de joints. Ajout de flèches au sol, réparations d'enrobé, fissures colmatées, repères kilométriques, caméras de circulation et écrans acoustiques sur certaines portions d'approche. Deux manches à air et un groupe d'oiseaux sont animés.

Douze voitures supplémentaires circulent sur l'autre chaussée. Les quinze voitures du trafic principal changent de voie avec accélération et décélération latérales progressives, clignotants et feux de freinage. L'éclairage des optiques utilise les géométries des modèles, sans lampes dynamiques supplémentaires. Le mode Piste libre coupe les deux flux. Les véhicules sont réutilisés ; les effets visuels disposent de réserves fixes de 192 traces, 40 particules de poussière et 24 étincelles.

Le tracé reste dérivé des données OpenStreetMap déjà créditées. Les nouveaux équipements et leurs emplacements sont une composition du jeu, pas un relevé exact des aménagements réels de Yokohama.

## Vérifications

Tests des quatre physiques : accélération/freinage, adhérence réduite, efforts combinés, stabilité, symétrie et cadences d'appel différentes. Essais de direction à 100/160/220 km/h. Parcours complet terminé pour les quatre voitures aux consignes de 140 km/h et 216 km/h, depuis les voies gauche et centrale ; un léger frottement de barrière reste possible au stress de 216 km/h dans la Silvia. Les limites d'adhérence restent présentes.

Tests d'animation : amplitudes bornées, retour au repos, roues dans leur débattement, redémarrage propre, aucune modification de l'état physique par l'animation. Vérification des deux flux de trafic et du mode piste libre, clignotants et freinage, nombre de nœuds constant pendant la conduite. Collisions SAT, pause, menu et audio natif contrôlés. Captures et séquence vidéo rendues depuis le jeu Windows réel.

Les performances observées sur la machine d'essai ne garantissent pas 60 FPS sur tous les PC. Les profils Android historiques ne sont pas validés.

## Fichiers

vehicle_physics.gd : direction. vehicle_visuals.gd : suspension et roues. road_details.gd : équipements, décor animé et profil des petites irrégularités. traffic_lights.gd : optiques du trafic. driving_effects.gd : réserves d'effets. main.gd : intégration et flux opposé. Tests complémentaires : tests/road_motion_qa.gd et tests/road_motion_preview.gd.

Le son Golf validé en 0.9 est conservé sans modification. Cette version reste un prototype privé avec les mêmes crédits et droits de ressources à régler avant diffusion.
