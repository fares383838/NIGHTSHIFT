# NIGHTSHIFT 0.11.0 — Vmax, direction et rendu Windows

## Golf R : vitesse et direction

La Golf reçoit une courbe de couple de jeu plus puissante à haut régime. Sa vitesse stabilisée mesurée sur sol plat passe de 248,50 à 314,74 km/h. L'ancienne courbe permettait une pointe de 263,80 km/h en sixième, puis perdait de la vitesse en septième ; la nouvelle courbe tient la pointe en septième à environ 5 687 tr/min. Le résultat provient des forces moteur, des rapports et de la traînée : le compteur n'est pas gonflé artificiellement. 0–100 km/h dans le modèle : 4,05 s. Il s'agit d'un réglage de jeu préparé, pas des performances certifiées d'une Golf R de série.

La direction de la Golf compense désormais une partie du sous-virage du modèle à haute vitesse. La cible latérale sous direction maintenue passe de 5,6 à 7,4 m/s. Une anticipation progressive du braquage entre 90 et 216 km/h corrige la déformation estimée des pneus. Les roues avant dirigent toujours la voiture par leurs forces de contact, sans déplacement latéral imposé ni recentrage sur une voie. Masse, adhérence et freinage sont conservés. Les autres voitures gardent leur calibration de direction et de moteur.

Lors d'une commande complète de 0,5 s à 280 km/h, le déplacement latéral passe d'environ 0,285 à 0,376 m. À 310 km/h : 0,262 à 0,358 m. Contrôles symétriques, contre-braquage et retour au relâchement testés. À cette vitesse, relâcher ne stoppe pas instantanément la vitesse latérale : anticiper l'appui et le freinage dans les grandes courbes reste nécessaire.

## Graphismes Windows

Finition commune du lobby et de la course : anti-crénelage MSAA 8×, filtrage anisotrope 16×, ombres directionnelles 4096, reflets du ciel en résolution 256, tonemapping ACES, occlusion ambiante et halo lumineux discrets. La peinture reçoit un vernis plus net et des reflets plus lisibles. L'interface et la netteté de la conduite sont préservées, sans flou de mouvement ajouté.

Le ciel, l'équilibre soleil/ambiance, l'eau, les matériaux de route et les bâtiments du port sont retravaillés pour renforcer le contraste des volumes et éviter l'aspect gris uniforme. Les montagnes du lobby ont une nouvelle grille à normales lisses et un matériau roche/végétation utilisant les textures locales ; leur relief et leur éclairage sont repris. Les nouvelles textures procédurales sont appliquées aux ressources existantes. Les fichiers source restent autonomes et ne téléchargent pas de contenu au lancement.

## Validation et limites

Les tests de physique contrôlent les quatre voitures, la stabilité, les forces des pneus, les différentes cadences et le freinage. Le nouveau test tests/high_speed_qa.gd vérifie 360 secondes de pleine charge sur plat, la tenue de la septième, la réponse à 160/220/280/310 km/h et le contre-braquage. Le parcours complet reste validé à une consigne de 140 km/h et au stress de 216 km/h. Les mesures maximales sur plat ne signifient pas que toutes les courbes peuvent être prises à 315 km/h.

La nouvelle qualité graphique est destinée à Windows ; le coût et le rendu sont vérifiés sur la machine d'essai et ne constituent pas une garantie de 60 FPS sur tous les PC. Les profils Android historiques ne sont pas validés. Le son Golf approuvé et sa DSG sont conservés, avec les mêmes sources et conditions de prototype privé.


Échantillon natif final : 1280 × 720, RTX 5060 Ti, limite 60 FPS, médiane 16,652 ms et p95 17,338 ms lors de l'essai rendu. La séquence utilise les commandes et la physique du jeu ; aucune pénalité de collision dans cet essai. Le contrôle DSG constate quatre montées de rapport et quatre effets synchronisés avec la nouvelle courbe moteur.
