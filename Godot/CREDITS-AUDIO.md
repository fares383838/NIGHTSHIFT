# Enregistrements audio — NIGHTSHIFT 0.9.0 — essai privé

Les moteurs utilisent désormais des enregistrements de voitures réelles, découpés et traités en boucles. Le moteur synthétique à oscillateurs a été supprimé. Le bruit de glissement des pneus reste un effet procédural discret et séparé.

## Skyline GT-R — banque skyline

- Auteur : martian.
- Source : skyline int drive skids 015.clip.wav, Freesound #194701.
- Page : https://freesound.org/people/martian/sounds/194701/
- Licence indiquée sur la page : Creative Commons 0 (CC0 1.0).
- Description originale : prise à bord d'une Nissan Skyline avec le conducteur. La génération et la motorisation exactes ne sont pas précisées ; ce n'est donc pas une prise certifiée de BNR34/RB26.
- Version source utilisée : aperçu MP3 HQ public de Freesound, décodé en mono 44,1 kHz.
- Extraits : 17,1 s (ralenti), 3,0 s (bas), 7,9 s (moyen), 28,8 s (haut).

## Porsche — banque porsche

- Auteur : victormalloy.
- Source : Porsche Exhaust.aif, Freesound #113214.
- Page : https://freesound.org/people/victormalloy/sounds/113214/
- Licence : Creative Commons 0 (CC0 1.0).
- Description : enregistrements de voitures de sport, échappement Porsche. Le modèle exact n'est pas identifié ; ne pas annoncer un enregistrement certifié de 930.
- Version source utilisée : aperçu MP3 HQ public de Freesound, décodé en mono 44,1 kHz.
- Extraits : 1,5 s, 2,9 s, 22,0 s et 26,6 s.

## Silvia — banque motor

- Auteur : DenisChardonnet.
- Source : Motor car #1, BigSoundBank / LaSonotheque, son 0290.
- Page : https://bigsoundbank.com/motor-car-1-s0290.html
- Fichier source : https://bigsoundbank.com/UPLOAD/bwf-en/0290.wav
- Licence : CC0 (domaine public), confirmée sur la page.
- Enregistrement de moteur automobile en accélération ; marque et modèle non précisés. Cette banque générique n'est pas un enregistrement de Silvia SR20DET.
- Extraits : 0,05 s, 0,8 s, 1,7 s et 2,25 s.

## Golf R active — extrait validé, banque golf_ref (essai privé)

- Auteur : **Johan De Haes / Proefritten**.
- Vidéo : **2018 VW Golf R 310 hp AKRAPOVIC exhaust POV test drive**.
- Source : https://www.youtube.com/watch?v=dmex5gWmJHc
- Présentation : https://proefritten.be/en/2018-vw-golf-r-310-hp-akrapovic-exhaust-pov-test-drive/
- Extrait de travail : 01:30–01:46 ; l'aperçu validé accélère le tempo de 12 % sans changer la hauteur, avec les réglages déjà entendus et approuvés.
- Empreinte SHA-256 de cet aperçu : a9f956be850141200a7cb6e61d0a5b3d168945502b6004735870f856955cd35f.

Cette version restaure cet enregistrement à la demande explicite du joueur pour son prototype personnel. Les droits de réutilisation et de publication n'ont pas été obtenus. Cette source n'est pas sous CC0 ; régler ces droits ou remplacer cette banque avant une diffusion. Le fichier complet de la vidéo n'est pas livré dans les sources du jeu.

Les quatre boucles golf_ref_idle/low/mid/high.wav sont découpées depuis l'aperçu validé lui-même : raccords de 35 ms et gain commun, sans ajouter d'égalisation, de saturation ou de stabilisation de hauteur. Trois transitoires golf_ref_dsg_N.wav de la même prise reçoivent seulement de courts fondus et un ajustement de niveau. Le détail des extraits figure dans assets/audio/recordings.json. En jeu, la hauteur suit le régime et les couches se mélangent : le résultat varie avec la conduite, ce n'est pas la lecture de l'aperçu complet.

L'effet de passage de rapport accompagne uniquement les montées sous charge, avec une courte coupure du moteur. Il utilise la prise sélectionnée, sans prétendre certifier chaque transitoire comme une mesure de la boîte exacte de la voiture.

### Ancienne banque Golf CC0, conservée mais inactive

EverydaySounds, **VW Golf R (Zoom H1, OST Lav).wav**, Freesound #268622 : https://freesound.org/people/EverydaySounds/sounds/268622/ — CC0 1.0. Prise près de l'échappement sur le circuit de Kyalami ; génération et boîte non certifiées. Les fichiers golf_*.wav de la version 0.8 restent dans les ressources pour revenir à cette banque, mais la Golf sélectionne désormais golf_ref. Les anciennes archives Windows 0.8 restent séparées.

## Fonctionnement commun et autres banques

Pour les autres banques : filtrage du continu et du grave parasite, atténuation des hautes fréquences, passage en mono, ajustement du niveau avec marge avant saturation, raccords par fondu de 55 ms et export WAV PCM 16 bits / 44,1 kHz. Les voix sont mélangées par bandes de régime avec fondus à puissance constante. La hauteur suit le régime physique du moteur, le volume suit la charge ; les changements de rapport produisent une courte baisse de charge. Aucune onde synthétique n'est ajoutée au son du moteur.

Les régimes de référence des boucles sont des estimations de calage pour le jeu, pas des relevés de banc. Les sons sont issus de voitures réelles, mais cette banque ne reproduit pas exactement les quatre motorisations. Les enregistrements de terrain contiennent leur ambiance et leur point de vue de microphone.

CC0 1.0 : https://creativecommons.org/publicdomain/zero/1.0/

Les crédits sont conservés par transparence même lorsque CC0 ne les impose pas.
