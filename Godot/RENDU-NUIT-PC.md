# NIGHTSHIFT 0.22.1 · Wangan après la pluie

## Activer le profil PC

Dans Godot 4.7.2, importe `project.godot`, sélectionne **Forward+** et lance `main.tscn` avec **F5**. Dans le jeu, choisis **Réglages → Graphiques → Qualité**. Active **Trafic routier** dans le showroom pour faire circuler les PNJ. Les réglages enregistrés sont repris au lancement.

`render_quality.gd` paramètre les deux scènes au démarrage. La course a son `WorldEnvironment` et la caméra du showroom a son propre `Environment`. Les deux utilisent la même ressource `Sky` et la même LUT 3D.

## Valeurs du profil Qualité

| Réglage | Valeur en course |
|---|---|
| Tonemapping | ACES, exposition 1,17, point blanc 6,50 |
| Étalonnage | LUT 3D 32³, contraste 1,095, saturation 1,04 |
| Bloom HDR | Additif, seuil 1,08, échelle HDR 3,55, plafond de luminance 16 |
| Intensité et force du glow | 1,54 et 1,20 |
| Niveaux de glow 1 à 7 | 0,17 · 0,48 · 0,41 · 0,24 · 0,103 · 0,032 · 0,006 |
| SSR | Pleine résolution, flou de rugosité élevé, 192 pas, tolérance de profondeur 0,21 |
| SSAO | Ultra, pleine résolution, cible adaptative 0,85, rayon 0,92 m, intensité 1,88 |
| Brume volumétrique | Densité globale 0,00067, grille 192 × 192, portée 1 560 m, albédo `#a6aace` |
| Brume de distance | De 135 à 1 940 m, lumière violette `#514668` |
| Distance caméra sur PC | 10 000 m en course et au showroom, 3 500 m dans le rétroviseur intérieur |
| Filtrage et anticrénelage PC | Anisotrope 16× sur les samplers de surface avec mipmaps, résolution native en Qualité, MSAA 8× |

Le menu **Graphiques → Anticrénelage** propose aussi FXAA, MSAA 4× et MSAA 2×. Le rétroviseur PC rend à chaque image du jeu en profil Qualité, à 1 024 × 230 avec MSAA 4×. La caméra de course et la caméra du showroom utilisent le viewport principal.

Les seuils de visibilité des éléments de décor ont été retirés sur PC. Les volumes englobants incluent les instances inclinées, les longues poutres et le mouvement des feuilles. L’occlusion et le LOD automatique des maillages sont désactivés. Le frustum continue d’écarter les objets entièrement hors champ. Le plan de la baie couvre 48 km de côté sur PC.

Les traits longitudinaux de la chaussée PC sont calculés directement dans le matériau d’asphalte, avec une couverture filtrée selon leur taille à l’écran. Cela évite le chevauchement des rubans de peinture avec l’enrobé aux changements de pente et l’apparition par à-coups des tirets sous-pixel.

Dans l’éditeur, les réglages de résolution SSR, SSAO, SSIL et de grille volumétrique se trouvent sous **Paramètres du projet → Rendering → Environment**, avec **Advanced** activé. Les valeurs de scène sont appliquées à l’exécution par `RenderQuality.apply()` et `RenderQuality._apply_fog()`. La LUT est construite par `RenderQuality._night_lut()`. Elle refroidit les ombres et tire les tons moyens vers le rose violet pendant que les hautes lumières gardent leur couleur.

Pour régler une source, commence par sa couleur et son intensité d’émission. Vérifie le reflet réel sur le bitume avec les SSR, puis règle la taille de son halo avec les niveaux de glow. Les feux des PNJ ont également des sources lumineuses pour éclairer la route et les surfaces voisines. Les SSR prennent les éléments opaques visibles en écran. La carte de radiance du ciel fournit des reflets de repli, y compris hors écran. [Documentation Godot sur l’environnement et le post-traitement](https://docs.godotengine.org/en/4.7/tutorials/3d/environment_and_post_processing.html)

## Matériaux et décor

- **Route** — `world.gd` relie `asphalt_surface.gdshader` à l’albédo `assets/asphalt.jpg`, à la normale `assets/asphalt_normal.jpg`, au masque d’usure `assets/asphalt_wear.png` et à la texture de relief 1024² `assets/asphalt_relief.png`. Le rouge code la hauteur, le vert la présence de granulats et le bleu leurs variations de teinte. Le relief proche utilise une parallaxe sur 12 échantillons avec une profondeur de 3,6 mm. L’humidité PC vaut 0,71 et l’intensité des rides de pluie 0,65. L’eau se répartit selon la voie, les ornières et le drainage. La surface opaque fournit profondeur, normale et rugosité aux SSR.
- **Ciel** — `lobby_nebula.gdshader` calcule le fond visible et la radiance utilisée par les matériaux réfléchissants, en partageant la forme de la nébuleuse et une partie du champ d’étoiles.
- **Brume** — `coastal_mist.gd` place 19 volumes le long de la route, au-dessus des quais et autour du front de mer. Le shader `coastal_mist.gdshader` fait dériver des couches bleues, violettes et roses au pied des immeubles. La brume de distance prolonge la séparation des plans. [Documentation Godot sur les volumes de brume](https://docs.godotengine.org/en/4.7/classes/class_fogvolume.html)
- **Glissières** — `wangan_guardrails.gd` suit la courbure du tracé et place les profils en W, les recouvrements, les fixations et les catadioptres. `galvanized_rail.gdshader` module la rugosité, le grain de zinc, le dépôt de sel et la pellicule humide.
- **Béton et murs antibruit** — `concrete_roadway.gdshader` ajoute les pores, les joints et les frottements des séparateurs. `acoustic_panel.gdshader` donne aux panneaux un parement perforé, des rainures et du ruissellement. Les chaperons au sommet et les capots des poteaux ont leur propre géométrie.
- **Éclairage routier** — `world.gd` espace les mâts de type sodium de 32 m sur les accès et de 44 m sur le pont, avec une seconde rangée décalée sur le séparateur. Les projecteurs varient en teinte et en intensité. `sodium_diffuser.gdshader` modélise le centre émissif, le plastique strié et le joint du diffuseur. Les stops de la Golf projettent un reflet rouge à courte portée sur l’enrobé et le changent instantanément au freinage. [Documentation Godot sur les sources lumineuses](https://docs.godotengine.org/en/4.7/classes/class_light3d.html)
- **Pont et skyline** — `wangan_bridge_details.gd` ajoute les sabots de haubans, les collerettes, les plateformes d’inspection et les goussets boulonnés. Les accès ont des longerons, des raidisseurs et des appuis de tablier. `wangan_skyline.gd` assemble six familles de tours avec des retraits, des couronnements, des piliers verticaux et des passerelles. `building_facade.gdshader` fait varier l’éclairage par bureau, étage et bâtiment. `yokohama_bay.gdshader` anime les reflets sur l’eau à partir des bâtiments générés, du ciel et des SSR.
- **Terminaux** — `daikoku_terminal.gd` place les grues, les conteneurs, les navires et les équipements d’exploitation sur les quais proches du tracé. Les balises rouges ont des clignotements déphasés via `port_warning_beacon.gdshader`.
- **Signalisation** — `wangan_infrastructure.gd` instancie les portiques, leurs passerelles, deux panneaux à messages lumineux et les projecteurs de puissance 4,2 et de portée 15,5 m. `wangan_sign.gdshader` extrait les inscriptions lumineuses de l’atlas. Les portiques de péage électronique et le matériel de surveillance sont placés par `wangan_service_works.gd`.
- **Circulation** — le parc prêt à être utilisé compte 23 véhicules dans le sens de la course et 18 en sens inverse. Les besoins de la simulation et la distance restante déterminent combien apparaissent à l’écran. `traffic_lights.gd` règle les émissions et les faisceaux des PNJ.
