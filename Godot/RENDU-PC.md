# NIGHTSHIFT · Profils de rendu

Le réglage **Auto** utilise PC Ultra sur une carte graphique dédiée avec
Forward+, PC Élevé sur les autres ordinateurs et le profil Mobile sur Android.
Le choix et les réglages personnalisés restent modifiables depuis l’onglet
Graphismes. Le moteur de rendu est choisi au lancement par Godot, pas par le
curseur : sur PC, le bouton Mobile Optimisé applique les budgets mobiles pour
la prévisualisation, sans remplacer le moteur en cours d’exécution.

- **PC Ultra** : rendu natif, TAA au lieu du MSAA 8×, ombres directionnelles à
  quatre cascades dans un atlas 4096², bloom bicubique, reflets écran sur
  Forward+, éclairage de contact et brume volumétrique bornée. Augmenter le
  plafond d’images ne garantit pas une fréquence sur un matériel donné.
- **PC Élevé** : échelle Auto, SMAA, atlas 2048², ombres deux cascades et
  chaussée détaillée, sans SSR ni brouillard volumétrique coûteux.
- **Mobile Optimisé** : conservation du rendu et des budgets mobiles de
  la route, du trafic, des phares, des ombres et du champ de vision.

La première course solo de chaque combinaison carte/voiture/effets prépare
les premiers matériaux à la position de départ : vues du jour et de nuit
derrière un écran très court, sans faire avancer la course ou son horloge.
L’entrée LAN, l’exécution sans affichage et les captures hors ligne n’attendent
pas ce préchauffage. Les shaders sont partagés et aucun tronçon supplémentaire
n’est créé par ce passage. Les variantes jamais visibles dans la zone de
départ ne peuvent pas toutes être préchauffées.

Le bouton **Compteur FPS** affiche la fréquence mesurée par Godot et le
95e centile du temps entre images (p95, millisecondes). Il est désactivé
en capture hors ligne : les images par seconde du fichier sont un format
de lecture, pas un résultat de benchmark.
