# NIGHTSHIFT 0.24.0 — Géométrie de la baie

Ouvrir `project.godot` dans Godot 4.7.2, lancer le projet avec F5 puis choisir **Prendre le volant**. Sur Windows, lancer `NIGHTSHIFT-Wangan.exe`. La vue extérieure large permet de suivre les portiques et les tours pendant la course. Le profil **Qualité** active les reflets SSR et le brouillard volumétrique sous Forward+.

La course chronométrée suit 3,48 km du tracé de Honmoku à Daikoku. Les données géographiques figurent dans `route.json` et `port.json`. Les bâtiments, les détails de construction et le second pont suspendu sont des compositions procédurales inspirées de la baie.

| Élément | Générateurs et matériaux |
| --- | --- |
| Accès sur viaduc | `wangan_viaduct.gd` extrude une dalle et quatre caissons à profondeur variable. Les piles chanfreinées portent des chevêtres et des appareils d’appui. |
| Joints et protection des voies | `road_details.gd` place 38 joints à peigne et utilise leur profil de 14 mm pour l’animation des roues. `wangan_guardrails.gd` construit les doubles lisses en W, les éclisses et les boulons. |
| Portiques et éclairage | `wangan_infrastructure.gd` assemble les treillis et les équipements au-dessus des voies. `wangan_street_lamps.gd` construit les mâts cintrés et oriente les projecteurs sur la chaussée. |
| Ville et installations portuaires | `wangan_skyline.gd` assemble les volumes des tours. `building_facade.gdshader` calcule la profondeur apparente des pièces derrière les vitres. `daikoku_terminal.gd` habille les quais et leurs grues. |
| Ouvrages de franchissement | `world.gd` et `wangan_bridge_details.gd` construisent le pont jouable à haubans. `harbour_suspension_bridge.gd` crée le pont suspendu de décor, ses câbles porteurs et ses suspentes. |
| Réponse à la lumière | `asphalt_surface.gdshader` combine granulats, normales, relief et rugosité distincte pour les zones sèches et mouillées. `galvanized_steel.gdshader`, `galvanized_rail.gdshader` et `concrete_roadway.gdshader` habillent les structures. |
| Eau et horizon | `yokohama_bay.gdshader` déplace la surface de l’eau et déforme les reflets des lumières de rive. `wangan_hinterland.gd` dessine deux rives lointaines et `wangan_road_continuation.gd` prolonge visuellement les chaussées au-delà des lignes de chronométrage. |

Dans `world.gd`, `build()` raccorde ces modules au parcours. `point_at(station, lateral)` renvoie un point en mètres pour un décalage par rapport à l’axe. `tangent_at(station)` fournit la direction locale. Ces coordonnées communes alignent les ouvrages sur le tracé en courbe.
