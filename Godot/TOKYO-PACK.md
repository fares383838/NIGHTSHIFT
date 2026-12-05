# Pack Tokyo — Aperçu Wangan Infini
Les douze modèles sont originaux et s’inspirent d’architectures de Tokyo, sans chercher à reproduire exactement un édifice ni un quartier.
- Shinjuku Cocoon, Roppongi Gate, Azabudai Terraces et Shiodome Axis : quatre gabarits de bureaux.
- Kanda Backstreet Exchange, Dogenzaka Media Corner, Ginza Lantern Arcade et Shinjuku Blue Alley : quatre immeubles urbains étroits, façades et enseignes en relief.
- Bayshore Orbital Forum et Aomi Tide Lab : deux compositions futuristes inspirées d’Odaiba.
- Minato Signal Tower et Sumida Silver Spire : deux silhouettes éloignées, inspirées de la tour de Tokyo et de la Skytree.
 
Les modèles en mètres partagent un shader spatial PBR et une petite planche de glyphes japonais. Chacun possède une surface et une version de détail réduit. La fonction de placement ne consomme aucun état du générateur de course. Les instances sont regroupées par maillage et recyclées sur sept slots PC ou cinq actifs en profil mobile, avec moins de lots et pas de projection dynamique sur mobile. Les bâtiments sont des décors sur des socles, hors des volumes de conduite ; aucun collider inutile. Le shader utilise une intersection analytique pour les pièces derrière les grandes façades vitrées à portée utile sur PC, et des fenêtres planes sur Mobile. Le cycle jour/nuit pilote les émissifs et, sur PC, deux projecteurs d’écran réutilisés ; les shaders du jeu conservent leur traitement pluie par profil.
 
Contrôle `tests/tokyo_pack_qa.gd` : 12 gabarits, empreintes, non-répétition latérale/longitudinale, et recyclage jusqu’à 54 km avec trois seeds en profils PC/mobile. Ce test n’est pas une mesure de FPS sur appareil physique. Ce module a été intégré dans une copie locale de l’aperçu Wangan Expressway ; les deux approbations restent distinctes.
