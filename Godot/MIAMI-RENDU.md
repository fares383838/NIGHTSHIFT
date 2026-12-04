# Miami After Dark

## Rendu
- Chaussée : asphalte PBR partagé, film humide irrégulier plutôt qu’un vernis uniforme, joints de réparation, plots réfléchissants. Les reflets directionnels du ciel et du décor sont approchés dans le matériau sans lecture d’écran. En Forward+ Ultra les réflexions d’écran prennent en charge les objets visibles ; le ciel et la sonde de district complètent le hors-écran.
- Forward+ Ultra : AgX, SSR à 72 pas et demi-résolution, brume volumétrique réagissant aux sources, SSAO/SSIL dans Brickell. Une sonde locale au plus, sans ombres, capture ponctuelle au changement de zone si le délai le permet. Pas d’illumination SDFGI.
- Mobile : conserve l’océan, l’émission, l’éclairage automatique, le bitume et les ombres de contact géométriques. Pas de SSR, SSIL ni brouillard volumétrique. Cible 60 FPS ; ajustement progressif de l’échelle de rendu à Miami infini sans influencer la simulation. Les mesures sur appareils sont distinctes.
- Mer et ciel : couches de nuages éclairées, vagues directionnelles, trajectoire lumineuse soleil/lune, écume liée à la vraie rive. Effets de lentille légers autour des phares et des feux de frein du joueur sur PC ; pas de copie écran pour cet effet.
- Voitures : chaleur des rotors issue d’un freinage, étincelles issues du contact de glissière, brève flamme à la levée de pied sous charge. Aucun changement de trajectoire, de collision, de freinage ou de points.

## Prévisualisation
Les caméras du trailer sont des scripts de capture isolés, en dehors du projet et de la scène de démarrage. Aucun export de build pour la validation visuelle.

Version 0.29.21. WAN/LAN : le protocole 10 est inchangé ; ni la disposition des routes ni les règles de conduite et de score ne dépendent de ces options de rendu.
