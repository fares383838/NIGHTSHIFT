# Modèles 3D des véhicules

Ces trois modèles de **Lexyc16** sont distribués sous licence [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/deed.fr).

| Fichier intégré | Œuvre originale |
| --- | --- |
| `SkylineR34.glb` | [Nissan Skyline R34 GT-R](https://sketchfab.com/3d-models/nissan-skyline-r34-gt-r-ff8fb2251dfa4bb9979e7022c5a6666c) |
| `SilviaS14.glb` | [Nissan 200SX Silvia S14](https://sketchfab.com/3d-models/f2a917a924734a89a020e7f970e55e7c) |
| `Porsche930.glb` | [Porsche 911 (930) Turbo 1975](https://sketchfab.com/3d-models/de1ffd344c41481892511f7fd332c136) |

Les modèles proviennent du [catalogue carros de pedrosoandre](https://github.com/pedrosoandre/carros/blob/main/CREDITS.md). Celui-ci a dédupliqué les sommets, réduit la géométrie, retiré les éléments inutilisés et appliqué une compression Meshopt. Pour le jeu, les fichiers ont été mis à l’échelle, centrés au sol et réexportés au format GLB sans compression Meshopt. Les variantes portant le suffixe `Traffic` réduisent davantage le nombre de polygones et regroupent les matériaux.

Les noms des marques et des modèles identifient les véhicules représentés. La licence porte sur les modèles 3D.

## Volkswagen Golf R 2019 — modèle fourni par le joueur

- Créateur indiqué dans le GLB : **Ddiaz Design** — https://sketchfab.com/ddiaz-design
- Œuvre originale : https://sketchfab.com/3d-models/2019-volkswagen-golf-r-ae63f9a1b236480588bd2e8dcce7b7b2
- Fichier original : 2019_volkswagen_golf_r.glb, intégré sous assets/GolfR2019.glb.
- Licence indiquée par la source : **Creative Commons Attribution – NonCommercial – ShareAlike 4.0** : https://creativecommons.org/licenses/by-nc-sa/4.0/
- La page mentionne « Based on a Racing Master 3d model » et crédite « ACMP Discord Server » : https://discord.gg/acmp

Le GLB fourni est conservé. La scène GolfR2019.tscn corrige l'échelle et le placement ; les scripts adaptent les matériaux, isolent les pivots de roues, animent disques et étriers et font réagir les feux au freinage. La variante GolfR2019Traffic.glb réduit la géométrie pour le trafic. GolfR2019TrafficMobile.glb regroupe ses surfaces par matériau, avec les mêmes triangles et textures. Ces adaptations du modèle sont fournies sous la même licence CC BY-NC-SA 4.0. Les autres ressources gardent leurs licences respectives.

Cette livraison est un prototype Windows pour essai personnel, sans usage commercial de ce modèle. Les droits nécessaires à une future publication commerciale ou sur une boutique ne sont pas établis pour cette Golf ; l'attribution de la page ne les remplace pas.

## Mercedes-AMG A 45 S 4MATIC+ (2020)

Modèle fourni par le joueur, attribué à [Ddiaz Design](https://sketchfab.com/ddiaz-design). [Œuvre originale sur Sketchfab](https://sketchfab.com/3d-models/2020-mercedes-benz-a45-s-amg-4matic-e8b8c7a1f083407b9eb5772bc61dcac1).

Le GLB original est conservé dans `assets/cars/`. La scène `MercedesA45S.tscn` et les adaptations du modèle appliquent le calibrage, les pivots de roues, les finitions et les optiques. Le modèle et ses adaptations sont fournis sous [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/deed.fr).

## Cinq modèles supplémentaires fournis par le joueur

| Véhicule | Créateur indiqué dans le GLB | Œuvre originale |
| --- | --- | --- |
| Golf IV R32 | [Ddiaz Design](https://sketchfab.com/ddiaz-design) | [Golf R32 Mk4](https://sketchfab.com/3d-models/2002-volkswagen-golf-r32-mk4-57fa4f06ba3e4eb09572796a4d76f546) |
| Audi RS 3 Performance | Ddiaz Design | [RS3 Sedan performance](https://sketchfab.com/3d-models/2023-audi-rs3-sedan-performance-baeb16a9d4234577a0a2ebea8a9e380e) |
| Porsche 911 GT3 RS | Ddiaz Design | [911 (991.2) GT3 RS](https://sketchfab.com/3d-models/2019-porsche-911-9912-gt3-rs-97ea84db846e4945961dffb8b2d7af18) |
| BMW M5 F90 | [OUTPISTON](https://sketchfab.com/outpiston) | [2018 BMW M5 (F90)](https://sketchfab.com/3d-models/2018-bmw-m5-f90-7e76fd2d8b6d4d29b3da2b87936f826d) |
| Mercedes-AMG C 63 Coupé | Ddiaz Design | [C63 AMG Coupe](https://sketchfab.com/3d-models/2017-mercedes-benz-c63-amg-coupe-3493e64daddc4c258280bab7bfbe7361) |

Les fichiers GLB d’origine sont conservés dans `assets/cars/`. Les scènes calibrées regroupent les surfaces par matériau et séparent les roues, les étriers et les optiques. Leurs adaptations sont fournies sous la licence indiquée dans les GLB, [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/deed.fr).
