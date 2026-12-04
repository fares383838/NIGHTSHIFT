# NIGHTSHIFT · Distance de vue Miami Infini

Aperçu local bâti sur la version 0.29.25. Le showroom, l’Accueil roulant, le
tracé fini et Wangan conservent leurs budgets de caméra existants.

| Réglage | Portée de la caméra en course |
| --- | ---: |
| PC Élevé / Performance | 1 000 m |
| PC Ultra | 1 200 m |
| Mobile Bas / Équilibré / Haut | 550 / 600 / 650 m |

La borne de la caméra est désormais liée au décor utile, pas à une valeur
de 10 km sans géométrie continue correspondante. Le terrain routier garde sa
couverture procédurale en avance. La distance ne modifie ni la seed du monde,
ni les spawns ou la simulation du trafic, ni le protocole LAN.

Le rendu de proximité garde les bâtiments complets ; la façade lointaine se
simplifie sans ajouter de collisions ou de lumières dynamiques. Des optiques
émissives simplifiées reprennent les positions des vrais feux des véhicules
du trafic, seulement de nuit et à distance utile. La taille minimale évite
le scintillement des feux subpixel. Le filtre PC 16× est appliqué aux
textures mipmappées compatibles ; le marquage procédural est antialiasé
séparément. Des seuils de détail et un biais de mipmaps plus sobres protègent
les profils mobiles.

Pour mesurer les performances en situation réelle, afficher la télémétrie
dans les paramètres et comparer les mêmes portions de jour et de nuit,
avec le même profil, la même résolution et les mêmes voitures. Une vidéo
enregistrée image par image ne mesure pas les FPS en jeu.
