# Golf 7 Phase 2 · Optiques arrière

Les feux arrière V3 reprennent le bloc Golf 7 R Facelift validé en rendu Blender. Le dessin est ajusté au modèle du jeu puis répliqué symétriquement. Le bloc de l’aile et celui du hayon restent séparés de chaque côté, sous la coque fumée.

| État | Rendu |
| --- | --- |
| Veilleuses | Crochet rouge microfacetté, bandeau du haut et arcs intérieurs |
| Freinage | Signature rouge renforcée, stops dédiés et troisième feu conservé |
| Clignotant | Filet ambre sous le rouge, balayé du hayon vers l’aile ; gauche et droite indépendants |
| Recul / antibrouillard | Canaux distincts des veilleuses et de l’ambre |

Les blocs suivent la suspension visuelle de la voiture. La coque et les catadioptres du modèle restent distingués des pièces lumineuses. L’émission est réglée par état plutôt que par une multitude de lumières par diode. La position dans le balayage est portée par les coordonnées du guide ambre, ce qui permet de conserver la séparation au joint.

## Commande des feux

- **FEUX** en course commande les clignotants, les feux de détresse et l’antibrouillard. Les veilleuses sont allumées par défaut. Sur clavier, **T** et **Y** commandent respectivement la gauche et la droite.
- **S** au roulage avant active le freinage. Dès la première mise à jour physique de la commande, les guides et segments rouges passent ensemble à `BRAKE_ENERGY` et le troisième stop s’allume. Au relâchement, les stops coupent immédiatement et les guides retrouvent l’état des veilleuses. À l’engagement de la marche arrière, la transmission active les modules blancs via `reverse_engaged`.
- Le balayage monte en 240 ms. Le cycle comporte 420 ms d’allumage sur 780 ms au total. Le dessin suit la répartition des zones du schéma fourni. Ces durées sont des réglages du jeu, et le schéma ne fournit ni chronogramme ni cotes d’optique.
- **Graphiques → Qualité** avec le moteur **Forward+** active le halo. Le profil utilise le seuil HDR `1.04`, le gain `2.35`, le plafond `9.0` et l’intensité `1.04`. Deux lumières locales rouges modulent le retour lumineux sur le pare-chocs. [Post-traitement Godot](https://docs.godotengine.org/en/4.7/tutorials/3d/environment_and_post_processing.html)

Les intensités, les états et la cadence se règlent dans `golf_rear_lamps.gd`. Le halo dépend du mode de rendu : une capture en Compatibilité ne valide pas le bloom Forward+ ni les performances sur appareil.
