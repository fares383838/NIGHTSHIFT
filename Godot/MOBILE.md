# NIGHTSHIFT 0.28.3 sur Android et iOS

Dans le jeu, ouvre **Réglages → Graphiques**. Sur un téléphone, le profil **Moyen** est sélectionné au premier lancement. Sur Windows, le profil **PC** démarre avec Forward+ et tes réglages PC. Les profils mobiles et les commandes tactiles ont leurs propres réglages dans la sauvegarde.

| Profil | Limite d’images | Résolution 3D | Distance caméra | Trafic infini, maximum par sens | Segments préparés devant |
| --- | --- | --- | --- | --- | --- |
| Faible | 30 i/s | 60 % | 1 500 m | 8 + 6 | 5 à 6 |
| Moyen | 30 i/s | 75 % | 2 000 m | 12 + 9 | 7 à 8 |
| Élevé | 60 i/s | 85 % | 2 500 m | 16 + 12 | 9 à 10 |

Le rendu 3D mobile est plafonné à 1 440 pixels sur le grand côté. Les cibles de 30 et 60 i/s demandent une mesure sur appareil. La physique conserve 60 mises à jour par seconde. Le Chrono Wangan garde ses règles et son trafic de référence. Les limites de PNJ ci-dessus concernent l’Autoroute infinie et la police garde son propre système. Après une baisse de profil en cours de partie, les véhicules civils déjà présents dans le sens du joueur terminent leur passage avant que les nouveaux remplissent le budget réduit.

Le bitume mobile utilise deux lectures de texture et des reflets de lampes en espace route. Les feux arrière du joueur se reflètent sur les trois profils. Moyen et Élevé ajoutent le véhicule civil visible le plus proche devant et un halo de post-traitement. Les lampes du décor utilisent des diffuseurs et des halos groupés. La piste mobile est éclairée par une seule directionnelle sans ombres. Android utilise Vulkan et iOS utilise le même rendu Mobile avec Metal.

Sur mobile, garde **GAZ** ou **FREIN / R** enfoncé avec un pouce et utilise l’autre pour diriger. **PHARES** et **ARRIÈRE** fonctionnent au maintien. **CLIGN. G** et **CLIGN. D** restent actifs jusqu’à une nouvelle pression ou un changement de côté. **VUE** change la caméra, **PAUSE** interrompt la course. Sur PC, **Simuler commandes tactiles** permet aussi de tester les boutons à la souris. Les réglages de taille et d’opacité s’appliquent aux boutons de course.

## Exporter et tester sur Android

1. Ouvre le fichier `project.godot` avec Godot **4.7.2**. Installe les modèles de la même version dans **Éditeur → Gérer les modèles d’exportation**.
2. Avec le gestionnaire du SDK Android, installe **Platform Tools**, la plateforme **Android 36** et les **Build Tools 36.x** pour le modèle utilisé ici. Renseigne les chemins de **JDK 17** et du SDK dans **Paramètres de l’éditeur → Export → Android**. Le test sur ce PC a fonctionné avec les Build Tools 35.0.1 en secours. [Documentation Android de Godot](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html)
3. Dans **Projet → Exporter → Android**, choisis **Exporter le projet**, laisse l’option de débogage activée et enregistre un `.apk`. Le préréglage utilise arm64, Vulkan Mobile, le paysage et les deux JSON de la carte.
4. Transfère l’APK sur ton téléphone et ouvre-le depuis son gestionnaire de fichiers, ou active le débogage USB et exécute `adb install -r NIGHTSHIFT-0.28.3-Android-arm64.apk`. Pour la publication, utilise un préréglage Gradle AAB et ta propre clé de signature.
5. Sur le téléphone, commence en **Moyen**. Essaie le chrono et l’infini, les deux pouces, l’orientation inversée en paysage, la reprise après une mise en arrière-plan et une session d’au moins 15 minutes. Compare fluidité, mémoire et chauffe avec **Faible**, puis **Élevé** sur un modèle plus puissant.

## Compiler pour iPhone et iPad

1. Sur un Mac, installe **Xcode**, son SDK iOS et les modèles d’export Godot **4.7.2**. Ouvre Xcode une première fois et associe ton compte développeur.
2. Dans **Projet → Exporter → iOS**, saisis ton **App Store Team ID** à dix caractères et un **Bundle Identifier** qui appartient à ton équipe. La configuration prépare un projet Xcode arm64, en paysage, avec une description d’accès au réseau local pour le LAN.
3. Exporte le projet dans un dossier vide, ouvre le `.xcodeproj`, puis choisis ton équipe dans **Signing & Capabilities**. Pour un essai sur appareil, active le mode développeur de l’iPhone ou de l’iPad et utilise **Run**. Pour TestFlight, configure les icônes de distribution, le profil de signature et l’app dans App Store Connect, puis archive depuis Xcode. [Documentation iOS de Godot](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html)
4. Le préréglage utilise **Mobile avec Metal natif**. Le pilote iOS `vulkan` passe par MoltenVK et nécessite les modèles correspondants. Les profils mobiles utilisent le brouillard de distance et les reflets du ciel, sans SSR, SSAO ou brouillard volumétrique. Vérifie les shaders de route, peinture, ciel et optiques sur l’appareil iOS cible. Le simulateur iOS Godot utilise Compatibility et ne valide pas ce pipeline. [Pilotes Godot](https://docs.godotengine.org/en/latest/classes/class_projectsettings.html#class-projectsettings-property-rendering-rendering-device-driver-ios) · [Fonctions des moteurs de rendu](https://docs.godotengine.org/en/latest/tutorials/rendering/renderers.html)

