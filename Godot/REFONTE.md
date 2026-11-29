# NIGHTSHIFT 0.15 — architecture et intégration

Cette version part du tracé Godot existant de Yokohama (3,48 km), avec quatre voitures, commandes clavier et tactiles, et vue cockpit pour la Golf. Le Showroom permet de choisir la conduite arcade et les poursuites avant une course. Chaque configuration garde ses propres records de temps et de score.

## Modules

| Module | Responsabilité | Point d’entrée |
| --- | --- | --- |
| `main.gd` / `main.tscn` | Charge le parcours et le garage, récupère les commandes, orchestre la simulation, les vues et les sauvegardes. | Scène principale, `_physics_process(dt)` à 60 Hz. |
| `arcade_vehicle.gd` | Intègre vitesse, inertie latérale, cap, transmission, freinage et transfert de charge. Le joueur évolue dans le repère de sa voiture. | `step(dt, steer, accelerator, braking)` avec des commandes normalisées. |
| `vehicle_physics.gd` | Fournit les profils, les interfaces de collision et la conduite quatre pneus disponible dans le Showroom. | `profile_for(code)`, `reset()`, `apply_impulse()`. |
| `risk_score.gd` | Mesure la distance entre deux rectangles orientés pendant le dépassement et gère score, série et record. | `lateral_clearance(...)`, `update()`, `collision()`. |
| `traffic_ai.gd` | Calcule les distances relatives, anticipe les coupes de trajectoire et réserve les voies pendant les changements. | `observe()`, `plan()`, `following_speed()`, `lane_reference()`. |
| `npc_driver.gd` | Convertit les consignes de voie et de vitesse en volant, accélérateur et frein. | `advance()` appelle le contrôleur physique partagé. |
| `pursuit.gd` | Gère quatre niveaux d’alerte, quatre unités réutilisables et un barrage partiel. | `advance()`, `register_contact()`, `reset()`. |
| `world.gd`, `wangan_infrastructure.gd` | Construit et habille le tracé, ses deux galeries, ses portiques, sa signalisation et son décor lointain. | `build()`, `point_at()`, `tangent_at()`, `update_visuals()`. |
| `render_quality.gd`, `speed_post.gdshader` | Appliquent le halo, l’étalonnage, la brume et le flou périphérique lié à la vitesse. | `RenderQuality.apply()`, `world.apply_visual_options()`. |
| `vehicle_audio.gd`, `road_audio.gd`, `vehicle_audio_buses.gd` | Mixent les banques moteur, le vent, le roulement, le turbo, la DSG et la sirène. | `update_state()`, `update_road()`, `play_passby()`, `update_pursuit()`. |

Le modèle arcade utilise une intégration planaire par tick. Depuis la version 0.15.1, le joueur, le trafic des deux chaussées et les patrouilles utilisent le même contrôleur, arcade ou quatre pneus selon le réglage. Chaque voiture possède son état physique et son profil. Les contacts du joueur utilisent des rectangles orientés balayés et transmettent l’impulsion aux deux voitures. Le score continu commence au-dessus de 200 km/h. Le frôlement est validé une fois la voiture entièrement dépassée, si l’écart mesuré est compris entre 0 et 900 mm. L’affichage en millimètres est arrondi à partir des volumes de collision et de leurs orientations au tick courant. Après six secondes, ou lors d’un choc, la série retombe.

La poursuite est une règle de jeu fictive. Les unités se rapprochent du joueur, se déplacent vers des voies adjacentes et deviennent plus nombreuses avec l’alerte. Les contacts passent par la résolution standard. Au dernier niveau, le barrage occupe une seule voie et apparaît en avance après vérification du trafic. Les véhicules banalisés rejoignent le même pool, avec feux intégrés. À basse vitesse, l’alerte baisse même si une unité est proche.

Les décors répétés sont regroupés et réutilisés par tronçons. Les sources lumineuses de galerie sont réservées à la zone proche, et l’éclairage des autres luminaires repose sur les matériaux émissifs. Les deux passages couverts et la silhouette de la ville sont des ajouts artistiques. Le moteur Mobile utilise la brume de profondeur et des ombrages de contact simplifiés. Le SSAO est réservé aux moteurs compatibles. Forward+ permet d’activer le brouillard volumétrique natif. [Matrice des moteurs Godot 4.7](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html)

Depuis la version 0.15.2, une impulsion significative désactive la prise de décision de voie et annule le changement en cours. Pendant la glissade, le véhicule utilise le solveur quatre pneus sans assistance de cap, y compris en arcade. Le PNJ se redresse à faible vitesse si nécessaire, puis rejoint la voie la plus proche de sa position réelle. Le trafic tient compte de sa position et de sa dérive pendant la récupération.

Depuis la version 0.15.3, un contact léger conserve son impulsion linéaire, mais induit moins de rotation et laisse le guidage actif. La glissade libre se déclenche après une forte impulsion latérale ou un choc de biais marqué. Le test `npc_recovery_qa.gd` couvre les deux cas.

Depuis la version 0.15.4, le multiplicateur d’adhérence latérale des PNJ vaut 1,10 contre 1,00 pour le joueur. Le contact utilise le centre du chevauchement des carrosseries pour le bras de levier. Le calcul de glissade dépend du choc transversal. La rotation induite par une succession de petits impacts est limitée et amortie.

Depuis la version 0.15.5, chaque changement de voie planifié est annoncé par les clignotants avant et arrière. Le délai civil varie de 1,52 à 1,90 s selon le profil. Les patrouilles attendent 1,65 s. Une seconde vérification de la voie intervient avant de déboîter. `traffic_wheels.gd` applique les angles de braquage et de rotation de la physique aux séparations de maillage créées par `tools/build_traffic_wheels.py`.

Depuis la version 0.15.8, les deux modes du joueur calculent leur braquage à partir de la commande de direction, avec retour progressif des roues au neutre. Ils intègrent le cap à partir de la rotation de la voiture. Le test `manual_steering_qa.gd` compare des trajectoires soumises à des caps routiers différents et couvre un braquage clavier sur le parcours.

### Réglage de la sensation de vitesse

La caméra et le post-traitement reçoivent la vitesse réelle en m/s depuis `main.gd`. `speed_feel.gd` convertit la vitesse en km/h pour calculer les courbes. `FOV_BONUS` définit l'ouverture supplémentaire maximale par vue, dans l'ordre Proche, Capot, Large et Cockpit. Le champ s'ouvre surtout entre 145 et 295 km/h, avec une courte accentuation à l'accélération. Il revient progressivement au freinage.

Le flou entre en jeu après 115 km/h, se renforce entre 155 et 305 km/h et épargne le centre. En cockpit, l'effet décroît vers les instruments. **Réglages → Graphiques → Flou de vitesse** l'active ou le désactive. Le shader échantillonne moins de fois l'image sur le moteur Mobile.

La vibration se renforce de 175 à 310 km/h. Elle agit sur les rotations locales, avec un maximum d’environ 0,23° en tangage et 0,21° en roulis dans la vue Proche. `SHAKE_STRENGTH` fixe l’intensité générale et `SHAKE_SCALE` permet de l’ajuster par vue. Un coefficient de 0,58 en cockpit conserve les instruments lisibles. Le test `tests/speed_feel_qa.gd` vérifie la progression, le freinage et le rendu du flou.

## Intégration pas à pas

1. Extraire `NIGHTSHIFT-Refonte-Sources.zip`. Dans Godot 4.7.2, importer `project.godot` et attendre la fin du premier import. Ouvrir `main.tscn` ou appuyer sur **F5**.
2. Ouvrir **Showroom**. Cocher **Conduite arcade**, **Trafic routier** et **Poursuites**, puis **Prendre le volant**. Sur Windows, **Z** avance, **S** recule, **Q** tourne à gauche, **D** tourne à droite et **C** change de caméra.
3. Pour ajuster la conduite, modifier le modèle dans `arcade_vehicle.gd` et les données partagées des véhicules dans `vehicle_physics.gd`. Pour changer les seuils ou le rythme de la course, ajuster les constantes de `risk_score.gd`, `traffic_ai.gd` et `pursuit.gd`.
4. Ouvrir **Réglages → Graphiques**. Le profil **Fluidité** désactive le halo et le flou de vitesse, réduit la résolution 3D et coupe les ombres. **Qualité** réactive les effets. Pour modifier les panneaux, remplacer l’atlas `assets/wangan-signs.png` en conservant l’ordre de ses cases défini dans `wangan_infrastructure.gd`.
5. Lancer les tests `tests/overhaul_qa.gd`, `tests/traffic_pressure_qa.gd` et `tests/traffic_ai_qa.gd` depuis la ligne de commande. Pour exporter, ouvrir **Projet → Exporter** et sélectionner **Windows** ou **Android**. Le projet utilise le moteur Mobile sur Android. L’APK livré est un essai privé ARM64 signé avec une clé de développement.
6. Sur téléphone, vérifier les commandes multitouch, puis relever les temps d’image sur un parcours complet, dans une galerie et au niveau d’alerte maximal. Faire le même essai après échauffement de l’appareil. L’objectif est de tenir 16,67 ms par image pour 60 FPS.

Exemple de test depuis le dossier du projet. Adapter la commande au nom de l’exécutable Godot installé.

```powershell
godot --headless --path . --script res://tests/overhaul_qa.gd
godot --headless --path . --script res://tests/traffic_pressure_qa.gd
```

Voir `AUDIO-MIX.md` pour le routage audio et `CREDITS-VEHICLES.md` / `CREDITS-AUDIO.md` pour la provenance des banques et modèles utilisés dans ce prototype privé.

## Vérifications de cette livraison

- Golf R en slalom contrôlé démarré à 280 km/h, minimum mesuré de 279,89 km/h à l’accélérateur sur la portion simulée.
- Frôlement de référence mesuré à 325 mm. Un scénario séparé valide la perte du combo au contact et les quatre niveaux d’alerte.
- Trafic civil testé en approche à 300 km/h, puis sur un parcours complet de référence avec 26 dépassements et zéro pénalité, en conduite classique et poursuites désactivées afin d’isoler l’IA.
- Moteur Mobile Vulkan sur RTX 5060 Ti à 1280 × 720, en mouvement avec trafic et poursuite, sur 180 images mesurées après échauffement. Médiane 16,66 ms, 95ᵉ centile 16,92 ms pour les deux préréglages extrêmes. L’installation et les performances sur téléphone restent à tester.
