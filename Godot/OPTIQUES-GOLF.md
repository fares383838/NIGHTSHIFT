# Golf 7 Phase 2 · Optiques arrière

Le rig construit les deux blocs sur la coque de la Golf R du projet. `OptiquesGolf7Phase2`, sous `VisualSuspension`, contient `Gauche` et `Droite`. Chaque côté sépare `Hayon` et `Aile` pour conserver la coupure centrale du feu.

| Zone | Hayon | Aile |
| --- | --- | --- |
| Fond | Fond chromé fumé et deux joncs | Fond chromé fumé et deux joncs |
| Veilleuses | Deux guides en L et rangée segmentée | Prolongement des deux guides et rangée segmentée |
| Stop | Troisième feu indépendant dans le becquet | Rangée de stops dédiée, guides et cellules inférieures à double intensité |
| Clignotant | Début du balayage ambre | Suite du balayage vers l’extérieur |
| Modules inférieurs | Chambre rouge d’antibrouillard et chambre blanche de recul | Cellules rouges de veilleuse et de stop |

La coque et les catadioptres proviennent du modèle Golf. Le script sépare leurs triangles par hauteur. La coque reçoit `golf_lamp_cover.gdshader`. Ses reflets de Fresnel et son vernis sont distincts des modules solides placés dessous. `golf_lamp_optic.gdshader` calcule le microrelief avec la position locale de chaque guide ou cellule et reçoit l’émission HDR par fonction. Pour les clignotants, l’abscisse UV de chaque segment encode sa position dans le balayage. Les joncs et fonds suivent la courbure échantillonnée sur le modèle.

## Commande des feux

- **FEUX** en course commande les veilleuses, la gauche, la droite, les feux de détresse et l’antibrouillard. Le contrôleur reçoit ces demandes dans `set_parking()`, `set_indicator()` et `set_fog()`.
- **S** au roulage avant active le freinage. Dès la première mise à jour physique de la commande, les guides et segments rouges passent ensemble à `BRAKE_ENERGY` et le troisième stop s’allume. Au relâchement, les stops coupent immédiatement et les guides retrouvent l’état des veilleuses. À l’engagement de la marche arrière, la transmission active les modules blancs via `reverse_engaged`.
- Le balayage monte en 240 ms. Le cycle comporte 420 ms d’allumage sur 780 ms au total. Le dessin suit la répartition des zones du schéma fourni. Ces durées sont des réglages du jeu, et le schéma ne fournit ni chronogramme ni cotes d’optique.
- **Graphiques → Qualité** avec le moteur **Forward+** active le halo. Le profil utilise le seuil HDR `1.04`, le gain `2.35`, le plafond `9.0` et l’intensité `1.04`. Deux lumières locales rouges modulent le retour lumineux sur le pare-chocs. [Post-traitement Godot](https://docs.godotengine.org/en/4.7/tutorials/3d/environment_and_post_processing.html)

Le découpage se règle dans `golf_lamp_geometry.gd`. Les intensités, les états et la cadence se règlent dans `golf_rear_lamps.gd`.
