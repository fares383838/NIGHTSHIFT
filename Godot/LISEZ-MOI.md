# NIGHTSHIFT — Wangan

Version Windows 0.24.0. La carte ajoute des accès sur piles et caissons, des doubles glissières, des portiques équipés, des tours étagées et un nouveau pont suspendu dans la baie. Le guide des scripts et des shaders se trouve dans `GEOMETRIE-BAIE.md`.

Interface 0.23.0 — lobby et HUD refaits : navigation Jouer/Garage/Réglages, compteur cyan, combos animés, alerte police et progression sauvegardée. Voir `INTERFACE.md` pour les scripts, la structure et la règle des crédits.

La visibilité étendue à 10 km, le filtrage anisotrope 16× et le MSAA 8× du profil Qualité PC sont conservés.

Voir `RENDU-NUIT-PC.md` pour le pipeline graphique, les shaders et les réglages exacts du profil Qualité.

En solo, **E** peut faire céder le véhicule devant toi sur la voie rapide. Active **Poursuites** dans le menu Jouer pour voir les nouvelles patrouilles et la phase de fouille. Voir `IA-TRAFIC-POLICE.md`.

Ouvre **Réseau local** dans le menu Jouer pour héberger ou rejoindre. Voir `RESEAU-LOCAL.md` pour les commandes du salon et le fonctionnement de la session.

Dans **Réglages → Graphiques**, choisis **Qualité** pour le bloom HDR, les reflets SSR, l’éclairage indirect et la brume volumétrique. Le jeu utilise le préréglage Qualité à la première ouverture sur PC. Les réglages personnalisés sont repris si tu as déjà joué.

L’onglet **Jouer** propose **Conduite arcade**, **Trafic routier** et **Poursuites**. Le score augmente au-dessus de 200 km/h et les frôlements successifs alimentent le multiplicateur. Le niveau d’alerte s’affiche au centre, en haut du HUD. Voir `REFONTE.md` pour les modules, les tests et les étapes d’intégration.

Direction plus vive, suspension amortie, mouvements de caisse aux changements d’appui et de rapport, roues réactives aux joints, trafic opposé, clignotants et nouveaux équipements routiers. Voir ROUTE-VIVANTE.md. Le son Golf approuvé est conservé.

Golf R réglée pour environ 315 km/h sur plat dans le jeu, avec une direction plus efficace à haute vitesse. Ce profil préparé est un réglage de jeu, pas une Golf de série certifiée. Voir VMAX-GRAPHISMES.md.

**Prendre le volant** lance un plan de 2,7 secondes autour de la voiture, qui roule à 18 km/h. Tu prends la main à cette même vitesse. Le chrono démarre au raccord avec la vue choisie dans les réglages. Clique sur **Passer** pour conduire tout de suite.

Les PNJ anticipent la vitesse des voitures devant et derrière eux, signalent leur intention, dépassent puis se rabattent à droite. Les accès de Yokohama ont des rails profilés, des panneaux acoustiques nervurés et une chaussée retravaillée. Les immeubles et le relief se fondent dans la brume. Dans **Réglages**, **Privilégier la fluidité** réduit les effets et, sur le moteur Mobile, la résolution 3D.

Sur Windows, ouvrir **Jouer à NIGHTSHIFT** dans le dossier des livrables ou lancer `NIGHTSHIFT-Wangan.exe` dans l’archive Windows extraite. L’APK d’essai privé est destiné aux appareils Android ARM64. Les performances sur téléphone restent à mesurer.

## Conduite

Chaque pneu calcule maintenant ses efforts longitudinal et latéral, sa charge et sa vitesse de rotation. Le moteur entraîne les roues par une boîte automatique, avec du retard de turbo. L’accélération et le freinage consomment une partie de l’adhérence disponible pour tourner. La Skyline répartit la motricité entre les deux essieux, tandis que la Silvia et la Porsche entraînent leurs roues arrière.

Q et D commandent directement les roues avant. Quand tu relâches les touches, les roues reviennent progressivement au neutre et la voiture poursuit sa trajectoire selon son inertie, son adhérence et le relief de la route. Pour suivre un virage ou redresser la voiture après un slalom, braque toi-même. Les sons de pneus indiquent une perte d’adhérence. Dans **Réglages**, l’option **ABS et antipatinage** agit sur la traction et le freinage.

Le poids, l’empattement, le couple et la transmission s’appuient sur les documents des voitures représentées. Les centres de gravité, les inerties et les coefficients des pneus sont réglés pour le jeu. Le calcul du châssis est longitudinal, latéral et en lacet. Le profil de la route fournit la pente, et les appuis de carrosserie sont représentés visuellement.

| Mesure sur sol plat dans le jeu | Skyline R34 | 200SX S14 | Porsche 930 |
| --- | --- | --- | --- |
| 0–100 km/h | 5,50 s | 7,53 s | 6,38 s |
| 100–0 km/h, réglage sec | 38,2 m | 38,7 m | 38,4 m |
| 100–0 km/h, adhérence réduite à 60 % | 60,5 m | 61,9 m | 61,4 m |

Ces résultats servent à vérifier la cohérence du modèle. La calibration contre des mesures de conduite réelle reste à faire.

- [Nissan Skyline GT-R V-spec II](https://www.nissan-global.com/EN/HERITAGE_COLLECTION/280_skyline_gt-r_v-spec_ii.html)
- [Rapports de transmission de la Skyline publiés par Nissan](https://global.nissannews.com/en/releases/skyline-and-skyline-gt-r-undergo-minor-model-change)
- [Brochure Nissan 200SX de 1994, archive](https://almtyopbovpccujencib.supabase.co/storage/v1/object/public/brochures/silvia-s14/1994-nissan-200sx-int-brochure.pdf)
- [Fiche historique Porsche 911 Turbo 3.0 de 1975](https://newsroom.porsche.com/dam/jcr:3c07547c-36bc-4e00-825c-5ac2bbe10805/Datenblatt%20911%20Turbo%203.0%20Coup%C3%A9.pdf.PDF)
- [Référence des équations de dynamique longitudinale, latérale et de lacet](https://www.mathworks.com/help/vdynblks/ref/vehiclebody3dof.html)

La caméra **Proche** est plus basse et suit la voiture à environ 4,5 m de son centre. Appuyer sur **C** ou cliquer sur **Caméra** pour passer entre **Proche**, **Capot**, **Large** et **Cockpit**. Le choix de départ se règle dans **Réglages → Caméra au départ**. La Golf utilise son habitacle 3D, les mains nues du conducteur et son combiné numérique lié à la vitesse, au régime et au rapport engagé. Les mains intègrent des ongles en relief, une peau nuancée et des plis aux articulations. Le volant tourne dans le sens du braquage, avec un retour amorti. Lors des gros braquages, les doigts se desserrent et les mains reprennent la jante tour à tour. La console centrale affiche le secteur et la progression. Le rétroviseur central affiche la route derrière à chaque image du jeu en mode **Qualité** sur Windows. Les autres modèles ont une vue à la première personne placée devant le pare-brise.

Le lobby démarre sur **Showroom**. La Golf R est proposée par défaut avec la Skyline, la Silvia et la Porsche dans le sélecteur. Clique sur **Prendre le volant** pour lancer une course. Les lignes Jantes / Aileron / Stage 2 / Poids du Garage affichent le style actuel. Le tableau de bord regroupe le chrono, la progression et le compteur avec le rapport engagé. Les roues tournent et braquent, les feux arrière réagissent au freinage et la carrosserie prend un léger appui à l’accélération et dans les changements de direction.

## Jouer sur Windows

Extraire l’archive puis lancer **NIGHTSHIFT-Wangan.exe**. La version Windows x64 fonctionne hors ligne et embarque le moteur.

| Commande | Clavier |
| --- | --- |
| Avancer | Z |
| Reculer | S |
| Tourner à gauche | Q |
| Tourner à droite | D |
| Changer de caméra | C |
| Appel de phares | E (maintenir) |
| Clignotant gauche / droit | T / Y (appuyer à nouveau pour couper) |
| Vue arrière | Espace (maintenir) |

S freine d’abord si la voiture avance encore. Utiliser les boutons à l’écran pour la pause et le retour au garage.

Choisir **GOLF R**, **BNR34**, **S14** ou **930** dans le Showroom. L’option **Trafic** active les dépassements et les pénalités de contact. Le chrono garde un meilleur temps par voiture et par mode.

## Le lieu

La course suit 3,479 km de la chaussée Honmoku → Daikoku de la Bayshore Route, autour du Yokohama Bay Bridge. Le centre horizontal de la chaussée, les deux lignes de côte intégrées et les emprises des bâtiments portuaires viennent d’OpenStreetMap. Le tablier, son profil vertical, les hauteurs sans mesure et les détails architecturaux sont reconstruits.

- [Données et licence OpenStreetMap](https://www.openstreetmap.org/copyright) — © OpenStreetMap contributors, ODbL 1.0
- [Documentation du pont par Shutoko](https://www.shutoko.co.jp/activities/database/bridge/bay-bridge/)
- [Plan technique du pont](https://www.jstage.jst.go.jp/article/coj1975/25/1/25_46/_pdf/-char/en)

## Sources du jeu

Dans l’archive source, importer **project.godot** dans Godot **4.7.2**, puis lancer le projet avec **F6** depuis `main.tscn` ou **F5**. Les fichiers `route.json` et `port.json` contiennent les données géographiques dérivées, avec leur provenance.

Les moteurs utilisent des enregistrements automobiles réels, mélangés et transposés suivant le régime, avec variations de charge et baisse de son au passage des rapports. Le son de glissement reste un effet procédural discret. La banque Golf provient d'une vraie prise de Golf R, la banque Skyline d'une prise à bord d'une Skyline, la banque Porsche d'un échappement Porsche et celle de la Silvia d'un moteur générique. Les modèles exacts ne sont pas certifiés. Voir CREDITS-AUDIO.md pour les sources et les transformations. Le profil d’export Windows fournit un exécutable autonome avec les ressources du jeu intégrées.

## Crédits des ressources

- Modèles des véhicules par **Lexyc16**, CC BY 4.0. Les liens, les modèles d’origine et les modifications figurent dans `CREDITS-VEHICLES.md`. Le jeu ajoute des pivots de roues, une suspension visuelle, des matériaux de peinture et une animation des feux arrière.
- [Qwantani Dusk 2 (Pure Sky)](https://polyhaven.com/a/qwantani_dusk_2_puresky), Greg Zaal et Jarod Guest, et [Asphalt Track](https://polyhaven.com/a/asphalt_track), Dimitrios Savva. Ressources Poly Haven sous CC0.
- Police Barlow Condensed par Jeremy Tribby. Licence SIL OFL fournie dans `OFL.txt`.
- Moteur Godot sous licence MIT. Les mentions du moteur et de ses composants sont dans `GODOT-LICENSE.txt` et `GODOT-COPYRIGHT.txt`.




## Golf R 2019 principale

Le modèle fourni par le joueur est intégré, avec roues animées, feux de freinage et profil de conduite propre. Voir GOLF-R.md et CREDITS-VEHICLES.md. Cette Golf est sous licence non commerciale ; ce prototype ne constitue pas une version autorisée pour une sortie commerciale. La Golf utilise l'extrait de Johan De Haes / Proefritten validé par le joueur et un effet DSG synchronisé aux montées de rapport sous charge. Cette source audio n'est pas sous CC0 et ses droits de réutilisation ou de publication n'ont pas été obtenus. Version d'essai privée ; régler ces droits avant diffusion. Voir CREDITS-AUDIO.md.

