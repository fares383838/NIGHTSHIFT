# Reprendre NIGHTSHIFT — version 0.24.0, 23 novembre 2026

## Ouvrir le jeu

Pour jouer, extraire `NIGHTSHIFT-Baie-Windows.zip`, ouvrir le dossier `NIGHTSHIFT-Baie`, puis lancer `NIGHTSHIFT-Wangan.exe`. Godot n'est pas nécessaire. Le raccourci `Jouer a NIGHTSHIFT.lnk` des livrables vise cette version.

Pour modifier, extraire `NIGHTSHIFT-Baie-Sources.zip`, installer Godot 4.7.2 et importer `project.godot`. F5 lance le projet. Laisser les modèles et textures être importés au premier démarrage. Les sources contiennent scripts, modèles, textures, enregistrements et données du tracé ; le cache `.godot` se reconstruit automatiquement.

## Carte de la baie 0.24.0

Les scripts procéduraux construisent les viaducs, les portiques et les luminaires ainsi que les tours et les grues de la baie. Les joints à peigne soulèvent les roues dans l’animation de suspension. La houle, les rangées de lumières de rive et les reliefs lointains prolongent le panorama dans la brume. Voir `GEOMETRIE-BAIE.md` pour retrouver les générateurs et les matériaux.

## État courant

Windows PC est la version de référence. Le projet est un prototype privé de course sur autoroute inspiré de No Hesi / Traffic Racer, sur environ 3,48 km entre Honmoku et Daikoku, avec le pont de Yokohama. Le tracé est dérivé d'OpenStreetMap, les structures et le paysage sont reconstruits.

- Golf R 2019 principale, Skyline GT-R BNR34, Silvia S14 et Porsche 930 ; peintures sélectionnables.
- Dynamique à quatre pneus, mode arcade, turbo/boîte automatique, ABS et antipatinage optionnels. Direction manuelle sans guidage de voie du joueur.
- PNJ partageant la dynamique véhicule, collisions et récupération, anticipation/clignotants avant changement de voie, roues animées. Appels de phares pouvant faire céder la voie.
- Police tactique solo, quatre niveaux, poursuite, fouille et retour au calme. Score de vitesse, frôlements et combos.
- Scène 3D de lobby et course avec ciel violet/rose étoilé. Route détaillée, skyline/port, ponts, brume, reflets et profil Forward+ PC. Le profil Qualité conserve distance 10 km, anisotropie 16× et MSAA 8×.
- Golf avec jantes noires, optiques détaillées, freinage LED instantané, clignotants séquentiels, appel de phares. Cockpit avec mains/volant animés et rétroviseur.
- Sons Golf et DSG approuvés conservés. Quatre banques moteur et ambiance routière.
- Réseau local ENet pour deux joueurs avec synchronisation véhicules/feux. Le panneau du lobby fonctionne ; aucun service multijoueur Internet n'est ajouté.
- Nouvelle interface 0.23.0 : Jouer / Garage / Réglages, navigation et survols animés, HUD épuré cyan, régime/rapport/vitesse, événements frôlement/slalom, combo et alerte police. Les anciens faux menus d'amélioration sans effet ont été retirés.
- Nouvelle progression solo sauvegardée : crédits, meilleurs score/distance/dépassements/slaloms/alerte. Récompense = floor(mètres / 20) + floor(points / 100), réglée une fois à la fin/abandon/restart/fermeture normale. Pas de récompense pendant l'introduction ou en LAN. Le solde ne finance pas encore de boutique.

## Commandes

Z avance, S freine puis recule, Q tourne à gauche, D tourne à droite. C change de caméra. Maintenir E pour les pleins phares. T/Y activent les clignotants gauche/droit ; répéter coupe. Maintenir Espace pour regarder derrière. Pause, son et menu Feux sont accessibles à la souris. Le départ joue une introduction roulante de 2,7 secondes ; Passer rend la main immédiatement.

## Fichiers à lire

- `INTERFACE.md` : architecture UI, structure des Controls et progression de la version 0.23.0.
- `main.gd`, `race_ui.gd`, `lobby_ui.gd`, `race_hud.gd`, `driver_progress.gd` : flux et interface.
- `vehicle_physics.gd`, `arcade_vehicle.gd`, `npc_driver.gd`, `traffic_ai.gd`, `pursuit.gd`, `risk_score.gd` : conduite et gameplay.
- `world.gd`, `lobby_background.gd`, `render_quality.gd`, `RENDU-NUIT-PC.md` : monde et rendu.
- `RESEAU-LOCAL.md`, `IA-TRAFIC-POLICE.md` : fonctionnalités réseau et IA.
- `LISEZ-MOI.md`, `CREDITS-VEHICLES.md`, `CREDITS-AUDIO.md`, licences fournies : usage et provenance.

## Vérification et sauvegardes

Les tests `tests/lobby_qa.gd`, `tests/race_hud_qa.gd`, `tests/driver_progress_qa.gd` et `tests/driver_flow_qa.gd` couvrent navigation, commandes, HUD, persistance et non-duplication des récompenses. `driver_flow_qa.gd` exige l'argument utilisateur `--smoke`. Utiliser un APPDATA de test. Le mode normal `-- --smoke` de Main valide les ressources et transitions dans l'exécutable exporté.

La sauvegarde reste `user://wangan.cfg`. Les préférences existantes sont reprises. Les anciens records de score sont migrés ; le nouveau solde et les distances historiques commencent à zéro. Ne pas promettre une cadence sur tous les PC ou un téléphone sans mesure. Les APK précédents ne correspondent pas à cette refonte PC.

## Ressources et continuité

Conserver les crédits des modèles et du moteur. La Golf fournie et le son approuvé ont des conditions propres documentées dans les fichiers de crédits ; cette livraison reste un prototype privé.

Pour changer de PC ou d'assistant, copier le ZIP source et ce résumé dans son stockage personnel. Le ZIP Windows seul ne permet pas d'éditer les scripts. La discussion n'est pas incluse dans l'archive.

Consigne de reprise : « Lis REPRISE.md et INTERFACE.md. Continue le projet existant. Conserve les commandes, les physiques validées et le son approuvé. Vérifie les changements dans Godot, puis fournis Windows et sources. »
