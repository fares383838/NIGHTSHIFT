# Son du parcours

`vehicle_audio.gd` mélange les quatre boucles d’origine de chaque moteur selon le régime et la charge. Au rupteur, il module la lecture de la bande haute. Le relâchement de l’accélérateur peut déclencher une courte décharge si le turbo était en pression. La Golf conserve les prises moteur et DSG validées pour le prototype privé. Voir [CREDITS-AUDIO.md](CREDITS-AUDIO.md).

`road_audio.gd` gère des voix réutilisables. Le vent augmente progressivement avec la vitesse. Le roulement et le ripage des pneus ont des couches séparées. Un dépassement joue un souffle latéralisé et une courte lecture filtrée de la banque du véhicule dépassé. La sirène synthétique dépend de la proximité des patrouilles.

`vehicle_audio_buses.gd` installe le mélange, le moteur, la transmission, le vent, les pneus, les dépassements gauche et droite et les poursuites. En vue cockpit, un filtre atténue les fréquences aiguës des sons extérieurs. Le jeu utilise six petits WAV originaux pour les nouvelles couches, générés à 22,05 kHz. Le moteur audio réalise le mélange et le rééchantillonnage. Le jeu transmet uniquement les paramètres et les événements.

## Intégration

1. Ajouter un nœud `vehicle_audio.gd` à la scène de course. Godot crée les lecteurs et les bus à son initialisation.
2. Appeler `update_state` avec le régime, le rupteur, la charge, le rapport, la pression turbo et la commande d’accélérateur. Appeler ensuite `update_road` avec la vitesse en m/s et le niveau de glissement, entre zéro et un.
3. Appeler `play_passby` une fois au croisement longitudinal du véhicule dépassé, avec la distance latérale en mètres et la vitesse relative en m/s. Appeler `update_pursuit` avec l’alerte et la proximité audible, entre zéro et un.
4. Passer `enabled = false` à la pause ou à la désactivation du son. Appeler `reset_run` avant un redémarrage ou un nouveau départ.

Lancer `tests/highway_audio_qa.gd` en projet pour vérifier les bus, la pression de turbo, le rupteur, le vent, les pneus, les passages latéraux et l’arrêt des voix. En mode graphique, fournir un chemin WAV après `--` pour enregistrer le mixage de contrôle.
