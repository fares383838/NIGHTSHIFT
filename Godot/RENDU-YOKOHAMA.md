# NIGHTSHIFT 0.17 · Rendu de Yokohama

Les réglages actuels de la version 0.22.1 sont dans `RENDU-NUIT-PC.md`.

Depuis la version 0.17.0, le showroom et la course partagent le ciel de nuit violet de Yokohama. Chacun possède son propre `Environment`, ce qui permet de régler l’exposition, la brume et les lumières selon le cadrage. Les réglages de coucher de soleil plus bas documentent la version 0.16.0.

Le préréglage **Qualité** de `render_quality.gd` sélectionne le tonemapping ACES, le bloom HDR, l’occlusion et l’éclairage indirect en espace écran. En course, les SSR calculent jusqu’à 128 pas par rayon à pleine résolution. Les réglages existants du joueur sont conservés. Sur une installation Windows neuve, la limite d’images et la VSync sont désactivées par défaut.

`asphalt_surface.gdshader` associe plusieurs échelles de relief à un masque de flaques et à une rugosité variable. Les bordures en béton et l’acier galvanisé de la route réagissent séparément aux lampadaires. `low_beams.gd` projette l’empreinte des feux de croisement. La touche **E** continue de commander les pleins phares.

`car_paint.gdshader` conserve les couleurs de peinture existantes et ajoute des paillettes métalliques, une teinte nacrée selon l’angle et un vernis. Les projecteurs, guides LED et cloisons de la Golf R utilisent des meshes sous les coques fumées, générés par `golf_front_lamps.gd` et `golf_rear_lamps.gd`.

## Ouvrir et modifier le rendu

1. Dans Godot 4.7.2, importe `project.godot`, ouvre `main.tscn`, puis lance le jeu avec **F5**. Dans le Showroom, prends la route avec la Golf R. Vérifie l’approche, les deux galeries, le tablier du pont et la descente vers Daikoku.
2. Sur PC, sélectionne **Forward+** en haut à droite de l’éditeur, puis **Qualité** dans les réglages graphiques du jeu. Le projet sélectionne le moteur **Mobile** sur Android et iOS. Sur PC, tu peux aussi lancer l’exécutable avec `--rendering-method mobile` pour vérifier ce chemin de rendu sur la carte graphique du PC. Pour démarrer sur une ancienne carte graphique, lance `NIGHTSHIFT-Wangan.exe --rendering-method gl_compatibility` depuis un terminal. [Moteurs de rendu Godot](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html)
3. La scène crée l’environnement et les matériaux au lancement. Dans l’arborescence **Remote** de l’éditeur, sélectionne **Atmosphère de Yokohama** pour inspecter la ressource `Environment` et **Soleil bas** pour l’éclairage directionnel. Pour conserver un changement, édite `world.gd` et `render_quality.gd`. Réapplique ensuite le préréglage ou relance la scène.
4. Pour conserver les reflets à un coût raisonnable, ouvre **Project → Project Settings → Rendering → Environment**. Le projet active **Half Size** pour SSAO et SSR. Le SSAO commence à disparaître à 32 m et s’efface à 88 m. Le brouillard volumétrique PC utilise une grille 64 en largeur et profondeur. [Paramètres Environment](https://docs.godotengine.org/en/4.7/tutorials/3d/environment_and_post_processing.html)

## Réglages par support

| Effet | Forward+ en qualité maximale | Mobile |
| --- | --- | --- |
| Éclairage principal | Soleil `#ffd39e` à `1.48`, ambiance froide `#9bb4d3` à `0.41` | Même soleil, ambiance à `0.44` |
| Colorimétrie | ACES, exposition `1.06`, contraste `1.10`, saturation `1.08` et courbe froide à chaude | Mêmes réglages de course |
| Glow | Seuil HDR `1.10`, intensité `1.10`, énergie HDR `2.15` | Seuil HDR `0.90`, intensité `1.55`, énergie HDR `2.15` |
| Reflets | HDR du ciel, vernis et SSR avec `40` pas, tolérance `0.22`, fondu `0.12 / 1.70` | HDR du ciel et reflets spéculaires des matériaux |
| Ombres de contact | SSAO rayon `0.78`, intensité `1.75`, influence directe `0.16` | Ombre de contact sous les véhicules et ombres directionnelles selon le préréglage |
| Brouillard | Profondeur `135–1940 m`, volume proche `165 m` à densité `0.0014` | Profondeur `110–1470 m` |

Dans **Graphiques → Effets avancés**, **Contacts** active le SSAO sur PC. **Complets** ajoute le SSR et le brouillard volumétrique avec Forward+. Sur Mobile, **Équilibré** démarre avec la résolution automatique, le halo, la brume et les ombres basses. Le MSAA et le flou de vitesse sont désactivés dans ce préréglage.

Le SSR s’appuie sur la géométrie opaque visible à l’écran. Le ciel fournit un reflet de secours quand cette géométrie sort du champ. Le rétroviseur PC rafraîchit son image à chaque frame avec une variante de l’environnement sans effets coûteux. Le moteur Mobile prend en charge le halo et la brume de profondeur. La matrice de Godot réserve le SSR et la brume volumétrique à Forward+, et indique que le SSAO natif est disponible sur Forward+ et Compatibility. [Effets d’environnement](https://docs.godotengine.org/en/4.7/tutorials/3d/environment_and_post_processing.html)

## Ajuster les matériaux et les décors

- `asphalt_surface.gdshader` règle les micro-normales, l’usure, les traces de pneus et l’aspect humide. Les coordonnées UV sont générées en mètres dans `_build_road()` de `world.gd`. Le matériau utilise `asphalt.jpg`, `asphalt_normal.jpg` et le masque d’usure `asphalt_wear.png` à 256 px. L’humidité vaut `0.57` sur Mobile et `0.71` sur PC. Le shader effectue trois lectures sur Mobile et jusqu’à cinq sur PC. Dans **Import**, garde les mipmaps. Active l’import VRAM compressé et ETC2/ASTC pour les textures de route sur mobile. Déclare la normale comme carte de normales et garde sa lecture linéaire.
- `road_markings.gdshader` contrôle l’usure des marquages blancs et jaunes. Le mesh des lignes est légèrement relevé au-dessus de l’enrobé pour éviter le scintillement dû à la superposition.
- `wangan_infrastructure.gd` place les portiques, les galeries et les pylônes. `mobile_roadside.gd` regroupe les glissières galvanisées, les écrans acoustiques, les réflecteurs et la végétation basse par tronçon de 136 m. Utilise `world.point_at(station, déport)` pour rester dans le repère de la route. Garde les gros volumes du paysage en maillages simples et affecte une portée plus courte aux petits accessoires.
- `wangan_dusk.gdshader` colore le ciel à partir de `dusk.hdr`. `SUN_DIRECTION` dans `world.gd` synchronise l’azimut du soleil, la lampe et les reflets de la baie. La radiance du ciel reste statique pendant la course.

## Valider les 60 images par seconde

1. Sur le téléphone cible, verrouille le jeu à **60 FPS** et relève les temps CPU et GPU sur le pont, à la sortie d’une galerie et avec le trafic dense. Teste après 10 minutes de chauffe. La cible est **16,67 ms par image**. Suis le 95e centile et les pointes de temps de rendu en plus de la moyenne.
2. Dans l’éditeur, ouvre **Debugger → Visual Profiler** et démarre la capture. Compare les mêmes segments en **Équilibré** et en **Fluidité**. Pour tester sur Android, configure le SDK et le JDK dans **Editor Settings → Export → Android**, puis sélectionne le préréglage **Android** dans **Project → Export**. [Débogueur Godot](https://docs.godotengine.org/en/4.7/tutorials/scripting/debug/debugger_panel.html) · [Export Android](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html)
3. Si le temps GPU dépasse le budget, teste successivement la résolution 3D à 75 %, les ombres basses et l’anticrénelage désactivé. Si le temps CPU domine, vérifie le coût du trafic et le nombre de lots visibles. Garde le réglage le plus élevé qui tient le budget sur l’appareil cible.
