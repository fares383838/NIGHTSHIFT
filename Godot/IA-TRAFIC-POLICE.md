# NIGHTSHIFT · Trafic et poursuite

## Appel de phares

En course solo avec le trafic activé, appuie sur **E** derrière une voiture sur la voie rapide. Le faisceau avant s’allume immédiatement et l’IA évalue le véhicule le plus proche dans son axe. La probabilité de céder dépend du style de conduite du PNJ. Il peut attendre qu’une place se libère ou garder sa voie.

La distance de détection est comprise entre 23 et 55 m selon la vitesse d’approche. Pour une voie libre et des vitesses proches, les quatre profils cèdent avec une probabilité de 59 à 91 %. Les écarts de vitesse et l’occupation de la voie ajustent cette probabilité. Le clignotant précède la trajectoire de 1,52 à 1,90 seconde. Une temporisation empêche de relancer plusieurs tirages par des appels répétés.

Sur ce tracé, la voie rapide est la voie de gauche. Le PNJ se rabat vers la voie centrale seulement après avoir vérifié les espaces devant et derrière et annoncé la manœuvre avec son clignotant droit. Il attend que le joueur passe, annonce son retour à gauche et vérifie de nouveau l’espace disponible. Le même contrôleur physique, la même anticipation et le même système de récupération après choc restent actifs.

## Poursuites

Active **Poursuites** dans le showroom. La vitesse excessive, les collisions, les frôlements et les changements répétés de direction près du trafic augmentent l’alerte. Les quatre paliers déterminent la pression, les renforts disponibles et l’arrivée éventuelle d’un barrage qui laisse d’autres voies ouvertes.

Une patrouille maintient la pression, une autre peut anticiper et intercepter, et les renforts se placent sur les flancs ou prennent le relais. La correction d’allure dépend de l’écart avec la position visée et tient compte du trafic. La tentative de mise en travers est réservée aux niveaux élevés, à une allure modérée et à un créneau dégagé. Le résultat dépend du contact entre les châssis.

Après 3,4 secondes sans contact visuel, le HUD passe d’**Alerte** à **Fouille**. Les patrouilles inspectent la dernière zone connue pendant 12 secondes, puis le HUD affiche **Zone quittée** pendant 4,5 secondes avant la disparition de l’indice. Si une patrouille retrouve le joueur pendant l’une de ces phases, la chasse reprend. Les véhicules, les courbes et les crêtes du tracé peuvent couper la ligne de vue.

## Architecture

- `main.gd` transforme l’appui sur **E** en demande unique, enregistre les événements de conduite et applique les consignes des deux IA à leurs véhicules.
- `traffic_ai.gd` sélectionne le véhicule, décide s’il cède, réserve la voie et pilote l’aller-retour via le mécanisme de changement de voie existant.
- `pursuit.gd` gère l’alerte, la visibilité, la fouille, le parc de véhicules et les rôles tactiques.
- `npc_driver.gd` traduit les vitesses et trajectoires souhaitées en commandes de conduite. Le solveur de contacts de `main.gd` calcule les effets sur les deux voitures.
- `race_ui.gd` affiche les quatre niveaux et les transitions de recherche. Les poursuites et les réactions du trafic s’exécutent en solo.

Les contrôles de régression se trouvent dans `tests/flash_yield_qa.gd`, `tests/lobby_qa.gd` et `tests/pursuit_elite_qa.gd`. Exécute un fichier avec `godot --headless --path . --script res://tests/flash_yield_qa.gd` depuis le dossier des sources.
