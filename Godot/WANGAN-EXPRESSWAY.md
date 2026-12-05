# Wangan Infini : Tokyo Expressway

Cette refonte s’applique au tracé **Wangan Infini** et à l’aperçu roulant de l’Accueil. Le tracé chronométré historique conserve sa géométrie. Le mode Miami ne reçoit pas ici la météo de Tokyo.

- Le tracé et les centres de voie ne changent pas en fonction des options graphiques. Les secteurs reprennent les mêmes courbes, raccords et identifiants procéduraux. Des portiques japonais bilingues, un péage ETC sans obstacle sur les voies, un tunnel fermé de 228 m et des écrans acoustiques habillent la route surélevée.
- Les fenêtres, enseignes, quais industriels et le pont inspiré du Rainbow Bridge utilisent des maillages préassemblés, recyclés au fil du trajet. L’illusion d’intérieur par parallaxe est réservée aux façades PC visibles à courte/moyenne portée. Les éléments d’arrière-plan ne possèdent ni collisions ni lumières dynamiques dédiées.
- Wangan Infini utilise un cycle visuel de 540 secondes. Le profil de pluie est déterministe en fonction de la seed et de l’horloge de session. Le mouillage agit sur le matériau de route, l’ambiance nuageuse sur le ciel et les éclairages ; la pluie visuelle disparaît sous la couverture du tunnel. La réverbération du moteur suit l’entrée et la sortie.
- Les paramètres existants règlent la qualité du rendu. Le Mobile limite le décor lointain et le nombre de particules ; un matériau plus simple conserve les reflets stylisés. Les mesures de FPS nécessitent un test sur appareil physique.

Tests Godot :
- `tests/wangan_geometry_qa.gd` : continuité, gabarits des voies et roulage soutenu.
- `tests/wangan_atmosphere_qa.gd` : seed, météo, aperçu Accueil, démarrage, retour menu, exclusivité Wangan et conduite à haute vitesse. Ajouter `-- --mobile` pour tester le profil Mobile.
