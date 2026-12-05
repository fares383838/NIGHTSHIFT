# NIGHTSHIFT · Tokyo/Wangan Infini

Aperçu local Godot 4.7.2 pour validation visuelle. Le chrono Wangan fixe et la carte Miami restent sur leur contenu d'origine. Le décor des voiries secondaires est visible mais pas jouable : l'autoroute principale garde ses deux chaussées, ses limites et sa simulation.

- 17 silhouettes originales inspirées de Tokyo. Les cinq nouvelles : Kanda Twin Crest, Konbini Akiba, Odaiba Tideline, Ginza Lantern Exchange et Marunouchi Offset Link. Relief géométrique au premier plan, fenêtres PBR avec parallax PC, enseignes japonaises et façades animées. Les repères Minato, Sumida et le pont sont des interprétations.
- Réseau urbain sous l'autoroute, flyover à trois niveaux, aire de rassemblement JDM façon Daikoku, nouveaux quais, cargos, grues à portique, conteneurs et raffinerie en baie.
- Marquages japonais, bornes SOS, ETC à barrières levées et confinées aux îlots, éclairage alterné et ventilateurs de tunnel. Reverb moteur pilotée par la position.
- Clipping caméra 1100/1200 m sur PC, 550/600/640 m sur profils mobiles. 5 tuiles d'avance PC, 3 mobiles (260 m par tuile). Les bâtiments proches sont regroupés par prototype et par tuile, les aménagements sont assemblés par surface, sans collision ni physique pour les détails hors chaussée. Le grain des matériaux utilise les mipmaps anisotropes. Dégradé de visibilité, shader PC natif réchauffé au chargement, parallax désactivé sur le renderer Mobile. Seul un cube de réflexion local est réaffecté dans Wangan Infini en Forward+ Ultra; en mobile et Compatibility, le ciel et les reflets analytiques prennent le relais.
- Cycle 540 s et météo déterministe. Les lumières suivent une alimentation nocturne commune; la couche de pluie module le bitume et les reflets, tandis que le tunnel protège la chaussée de la pluie directe. L'eau a son propre éclairage analytique pour préserver le bleu à minuit.

Les tests automatisés de géométrie, de logique et de roulage ne sont pas un benchmark. Les FPS PC/Android doivent être mesurés sur le matériel cible; la cadence d'encodage d'une vidéo ne mesure pas ces FPS.
