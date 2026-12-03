# Héberger et rejoindre NIGHTSHIFT

1. Installe la même version du jeu sur tous les appareils. Choisis ta voiture et la destination dans le lobby.
2. Dans **Serveurs → Héberger**, choisis le mode, le nom du salon et éventuellement un code. Garde le port UDP **7777** ou indique un port libre. Clique sur **Ouvrir le salon** puis sur **Lancer la course**.
3. Sur le même Wi-Fi, sélectionne le salon dans la liste. À distance, l’hôte copie son IP publique et son port. Dans **Serveurs → Rejoindre par IP**, colle cette adresse et renseigne le code si nécessaire.
4. Les adresses sont masquées à l’écran par défaut. Les boutons de copie restent utilisables. Si la box ne fournit pas son IP publique, **Chercher IP publique** la demande au service HTTPS ipify. Le salon accepte quatre pilotes au total et reste joignable pendant la conduite. Quitter en tant qu’hôte termine la session de tous les joueurs.

L’hôte tente automatiquement une redirection UDP par UPnP et la retire à la fermeture normale du salon. Avec « LAN uniquement », la connexion locale reste possible. Si ta box possède une IPv4 publique, tu peux aussi rediriger manuellement le port UDP du jeu et autoriser NIGHTSHIFT dans le pare-feu. Un accès sous CGNAT peut nécessiter un autre hôte disposant d’une IPv4 publique. Le port UDP 27889 sert à la découverte locale. L’annuaire en ligne est facultatif.

L’hôte choisit la carte, la graine et les secteurs, simule le trafic partagé de l’autoroute infinie et relaie les déplacements et les feux des joueurs admis. Un Chrono démarré à deux conserve le duel classé. À trois ou quatre au départ, la conduite est libre. L’indicateur de latence mesure le lien avec l’hôte, ou la moyenne des invités sur l’appareil hôte.
