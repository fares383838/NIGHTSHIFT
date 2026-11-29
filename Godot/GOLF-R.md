# Golf R principale — prototype Windows 0.11.0 — essai privé

La Golf R 2019 fournie par le joueur est sélectionnée par défaut pour les anciennes sauvegardes et les nouvelles installations. Les modèles précédents restent accessibles depuis SHOWROOM. Un identifiant stable sauvegarde ensuite le choix du joueur.

La scène corrige la taille du GLB fourni (longueur cible 4,276 m) et son placement. Les roues tournent, les roues avant braquent, les disques suivent la rotation et les étriers restent fixes en rotation. Les feux rouges réagissent au freinage. Les éléments de moteur cachés sous le capot fermé ne sont pas dessinés. Le trafic utilise une variante simplifiée.

Le profil de conduite est propre à la Golf : quatre cylindres turbo, transmission intégrale à biais avant et boîte automatique à sept rapports. La masse, l'empattement, les dimensions et les rapports s'appuient sur la fiche Volkswagen US MY2019 DSG. Les répartitions de charge, coefficients de pneus, inerties et courbe de couple interpolée restent des réglages de jeu. La répartition des deux démultiplications finales entre rapports est un calage du modèle, à confirmer pour une simulation fidèle. La version 0.11 ajoute une préparation de jeu à haut régime et une compensation de sous-virage à haute vitesse ; voir VMAX-GRAPHISMES.md.

Fiche de référence : https://newspress-vwusamedia.s3.amazonaws.com/documents%2Foriginal%2F8730-2019GolfRTechnicalSpecifications.pdf

Voir aussi ROUTE-VIVANTE.md pour la conduite allégée, les animations et les équipements routiers de 0.10.

## Validation

- Quatre roues et deux roues directrices, deux matériaux de feux réactifs : vérifiés.
- 0–100 km/h sur sol plat dans le jeu : 4,05 s ; freinage 100–0 : environ 38 m. Résultats numériques de jeu, pas une certification du véhicule réel.
- Symétrie, contre-braquage et relâchement à 100/160/220 km/h : validés.
- Parcours de 3,479 km terminé avec commandes numériques simulées aux cibles 140 et 216 km/h. La Golf évite les barrières dans ces essais.
- Menu/course, pause, retour au lobby, quatre voitures, collisions et peinture : vérifiés.

## Son approuvé et DSG

La banque active golf_ref utilise désormais la prise de Johan De Haes / Proefritten que le joueur avait validée, à partir de l'aperçu « Golf-7R-accelerations-nerveuses ». Les seules nouvelles transformations des boucles sont le raccord et le niveau ; pas de nouvelle égalisation, saturation ou stabilisation de hauteur. La hauteur et le mélange restent adaptés au régime moteur en temps réel.

La coupure DSG et un transitoire de la même prise accompagnent chaque montée de rapport sous charge. Pas d'effet au rétrogradage ou en roue libre ; le bouton Son, la pause et le retour au menu arrêtent toutes les voix. Le test d'accélération vérifie un déclenchement par montée de rapport effective. Cette intégration sonore est conservée ; la conduite est allégée en 0.10, comme décrit dans ROUTE-VIVANTE.md.

Source : https://www.youtube.com/watch?v=dmex5gWmJHc

Version d'essai privée à la demande du joueur. Aucune autorisation de réutilisation ou de publication de cet extrait n'est établie. Voir CREDITS-AUDIO.md pour la provenance, l'empreinte de l'aperçu et les droits à régler avant diffusion. L'ancienne banque EverydaySounds CC0 reste présente mais inactive.

## Conditions du modèle

La Golf est issue d'un modèle sous CC BY-NC-SA 4.0. Ce prototype est destiné à un essai personnel. Voir CREDITS-VEHICLES.md avant toute diffusion ou exploitation commerciale.
