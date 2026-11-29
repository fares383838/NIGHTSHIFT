# NIGHTSHIFT — Interface 0.23.0

L'interface est intégrée au jeu. Ouvrir `project.godot` avec Godot 4.7.2 et lancer la scène principale avec F6/F5, ou ouvrir l'exécutable Windows fourni. Aucun nœud à reconstruire manuellement.

## Modules

| Fichier | Responsabilité |
| --- | --- |
| `race_ui.gd` | CanvasLayer, palette, création des Controls, navigation, commandes, pause/résultats, transitions de l'introduction. |
| `lobby_ui.gd` | Pages Jouer/Garage/Réglages, solde et records, choix de voiture et peinture. |
| `race_hud.gd` | Tachymètre dessiné, vitesse lissée, rapport, compte-tours, combo, événements et indice de recherche. |
| `driver_progress.gd` | Progression solo persistante, attribution unique des crédits, migration des anciens scores. |
| `graphics_menu.gd` | Réglages graphiques et choix des profils existants. |
| `lan_ui.gd` | Héberger/rejoindre une session locale et état du salon. |
| `main.gd` | Données réelles de conduite, score, police et cycle de vie de la course. |

Les deux polices Barlow Condensed fournies sont réutilisées. La palette associe anthracite, blanc et cyan ; le fuchsia signale les frôlements et le rouge les poursuites/le rupteur. Les éléments 2D sont des Controls et des dessins vectoriels, sans image de menu aplatie. La voiture et le ciel restent en 3D.

## Arbre créé au démarrage

```text
Main (Node3D, main.gd)
├── Yokohama (monde jouable)
├── LobbyBackground (scène 3D existante)
└── RaceUI (CanvasLayer, race_ui.gd)
    └── Interface (Control, plein écran)
        ├── MainMenu (PanelContainer transparent)
        │   └── LobbyStage (Control)
        │       ├── Shade (dégradés dessinés)
        │       ├── Logo + HBoxContainer de navigation
        │       ├── VBoxContainer crédits
        │       ├── PlayPage (Control)
        │       │   ├── Labels de parcours et record
        │       │   ├── VBoxContainer de CheckButtons de mode
        │       │   └── StartSolo (Button)
        │       ├── GaragePage (Control)
        │       │   ├── Label de sélection
        │       │   ├── HBoxContainer des voitures
        │       │   └── HBoxContainer de peinture + Button de départ
        │       ├── SettingsPage (Control)
        │       │   └── VBoxContainer audio, aides, vues, raccourcis, graphiques
        │       ├── HBoxContainer de records / VBoxContainers de statistiques
        │       ├── VBoxContainer du nom du véhicule
        │       └── MultiplayerLan (PanelContainer + bouton LAN)
        ├── RaceHUD (Control, race_hud.gd)
        │   ├── Labels section / chrono / distance + ProgressBar parcours
        │   ├── StyleScore (Control : score, multiplicateur, délai de combo)
        │   ├── WantedStatus (PanelContainer : Label + WantedMeter)
        │   ├── StyleEvent (Control : titre et récompense animés)
        │   ├── Tachometer (Control dessiné : arc, aiguille et graduations)
        │   │   └── Labels vitesse, unité, rapport, régime et clignotants
        │   ├── HBoxContainer de boutons vue / pause / son
        │   ├── LightsMenu (MenuButton)
        │   └── Labels contact et aide clavier
        ├── Commandes tactiles existantes (Control)
        ├── Introduction cinématique (Control)
        ├── PauseAndResults (PanelContainer plein écran)
        ├── GraphicsSettings (PanelContainer plein écran)
        └── LanDialog (Control plein écran)
```

Le canevas logique reste 1280 × 720 et utilise l'étirement `canvas_items` du projet. Les informations placées à droite et en bas utilisent des ancres correspondantes. Les fonds décoratifs ignorent la souris ; les fenêtres modales interceptent les clics.

## Navigation et interactions

- **Jouer** : course et trois options réelles, puis départ en un clic. L'introduction roulante reste présente et son bouton Passer fonctionne.
- **Garage** : quatre voitures et quatre peintures fonctionnelles. La sélection est unique, reflétée sur le modèle 3D et sauvegardée comme avant.
- **Réglages** : audio, ABS/antipatinage, caméra de départ et panneau graphique.
- **Multijoueur local** : salon LAN existant, accessible par le bouton de session. Le LAN garde ses règles actuelles, avec progression solo séparée.
- **Pause** : boutons Reprendre, Graphiques et Retour au garage. Les résultats proposent Rejouer immédiatement et indiquent les crédits gagnés.

Les pages apparaissent immédiatement et terminent un fondu de 160 ms. Les survols utilisent 120 ms sans déplacer les Containers. Un frôlement/slalom produit une impulsion de 180 ms, puis le message s'efface ; la conduite et les feux gardent leur réactivité d'origine.

## HUD lié au gameplay

`RaceUI._process(delta)` transmet les données à `live_hud.advance(delta)`. La vitesse affichée et le score utilisent un lissage dépendant du temps. La vitesse physique, le calcul des points et les commandes ne sont pas lissés par l'interface. `reset_run()` purge les anciens événements au départ d'une course.

- Rapport : `R` quand la marche arrière est engagée, `N` pour un rapport nul, sinon la valeur réelle de la boîte.
- Régime : arc et aiguille liés à `engine_rpm / redline_rpm`, impulsion rouge au-delà de 90 % du régime maximal.
- Combo : multiplicateur réel de `risk_score.gd`, avec barre du temps restant (fenêtre de 6 secondes). Les distances de frôlement proviennent du calcul existant, affichées en millimètres.
- Slaloms : inversion d'un changement de voie en moins de 4 secondes, à partir de 169,2 km/h, avec trafic à proximité. Le comptage fonctionne aussi lorsque les poursuites sont désactivées.
- Police : quatre segments d'alerte, clignotement rouge en poursuite, état Fouille et Zone quittée avec le compte à rebours existant.

Raccourcis affichés : **Z** avancer, **S** freiner puis reculer, **Q/D** diriger, **C** changer de vue, **E** appel de phares maintenu, **T/Y** clignotants, **Espace** vue arrière maintenue. Pause et son restent accessibles par les boutons discrets en haut à droite. Le menu Feux conserve les détresses et l'antibrouillard de la Golf.

## Progression et sauvegarde

Le même `user://wangan.cfg` conserve une nouvelle section `driver_progress`. Les anciens records de temps restent intacts ; les anciens scores sont repris pour le meilleur score. Aucun argent ou kilométrage historique n'est inventé.

Règle de crédits introduite dans cette version :

```text
crédits d'une course = floor(distance parcourue en mètres / 20)
                    + floor(score de la course / 100)
```

La distance cumule uniquement la progression vers l'avant pendant la conduite solo. L'introduction et le LAN ne rapportent pas de crédits. Le règlement intervient une seule fois à l'arrivée, au retour au menu, au redémarrage ou à la fermeture normale de la fenêtre. Pause/reprise ne règle pas la course. Une session sans mouvement ni score ne compte pas comme une course.

Le lobby montre le solde total et les meilleurs résultats par course : distance, score, dépassements, slaloms et niveau d'alerte. Ce sont des records sauvegardés, pas des nombres décoratifs. Les crédits sont actuellement un compteur de progression ; aucune boutique ni dépense n'est ajoutée.

`Main._ready()` crée `DriverProgress` après lecture du ConfigFile. `begin_run()` ouvre une course ; `observe(...)` reçoit les résultats ; `settle()` écrit le bilan dans le ConfigFile puis Main sauvegarde. Cette séparation évite les récompenses dupliquées. Pour changer la règle, modifier `METRES_PER_CREDIT` et `POINTS_PER_CREDIT` dans `driver_progress.gd`.

## Vérification

Les tests sont dans `tests/`. Lancer Godot en mode headless avec `--path <dossier Godot> --script res://tests/<nom>.gd`. Utiliser un dossier APPDATA de test pour isoler les préférences. Les exports excluent ces tests.

Les captures de validation utilisent des états de course contrôlés pour montrer les événements et l'alerte ; les données de test ne remplacent pas la sauvegarde du joueur.
