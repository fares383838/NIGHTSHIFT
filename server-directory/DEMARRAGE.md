# Activer les salons Internet de NIGHTSHIFT 0.28.4

Le Wi-Fi local fonctionne directement depuis **Serveurs**. Pour jouer depuis deux réseaux différents, l’annuaire trouve les salons et le jeu transmet la course en direct par UDP.

1. Avec Node.js et un compte Cloudflare Workers Free, ouvre un terminal dans ce dossier. Lance les deux commandes suivantes, puis copie l’adresse HTTPS affichée.

   ```sh
   npx wrangler login
   npx wrangler deploy
   ```

2. Sur les deux jeux, ouvre **Serveurs → Annuaire en ligne** et enregistre cette même adresse, par exemple `https://nightshift-annuaire.monsousdomaine.workers.dev`. Tu peux aussi renseigner `url` dans la section `[annuaire]` du fichier `servers.cfg` du dossier de données utilisateur Godot.
3. Sur la box de **l’hôte**, vérifie l’ouverture UPnP du port de jeu (**UDP 7777** par défaut). Pour une redirection manuelle et la mesure du ping depuis Internet, redirige **le port UDP choisi et UDP 27889** vers le PC ou le téléphone hôte. Autorise l’accès du jeu dans le pare-feu de cet appareil. L’hôte doit avoir une IPv4 publique routable. Sur un accès sous CGNAT, demande une IPv4 publique à ton fournisseur ou héberge depuis un réseau qui en dispose. L’invité n’a aucun port à ouvrir et peut rejoindre depuis la 4G/5G.
4. Sur l’appareil hôte, ouvre **Créer un salon**, coche **Publier sur Internet**, puis ouvre le salon. Sur l’autre réseau, le salon apparaît dans **Serveurs**. Un salon **Privé** reste visible dans la liste et exige son code à quatre chiffres à la connexion.

Le navigateur actualise la liste toutes les 5 secondes. L’hôte publie sa présence toutes les 10 secondes et la retire en quittant proprement. Le Worker masque une publication sans nouvelles après 30 secondes. Le ping mesure l’aller-retour UDP vers l’hôte et affiche « — » tant qu’aucune réponse n’est reçue. Le partage de connexion et les Wi-Fi invités peuvent isoler les appareils entre eux.

Le Worker utilise un Durable Object SQLite. Son API expose `GET /rooms`, `PUT /rooms/{id}` et `DELETE /rooms/{id}`. Il déduit l’IPv4 publique de la requête Cloudflare et enregistre les métadonnées du salon. L’hôte garde le jeton de publication et le code privé. Le code constitue une barrière d’accès au jeu et le trafic ENet direct circule sans chiffrement. L’annuaire publie l’IPv4 de l’hôte pour permettre à l’invité de se connecter.

## iPhone et iPad

Sur macOS, exporte avec Godot 4.7.2 et termine la signature dans Xcode. Pour activer la découverte LAN, le profil Apple doit autoriser `com.apple.developer.networking.multicast`, déjà déclaré dans le préréglage Godot. Sur l’appareil, accepte l’accès **Réseau local**. L’annuaire Internet utilise HTTPS et la partie utilise ENet en UDP comme sur Android et Windows. [Exigences de découverte locale Apple](https://developer.apple.com/documentation/Technotes/tn3179-understanding-local-network-privacy)

[Configuration des Durable Objects SQLite](https://developers.cloudflare.com/durable-objects/reference/durable-objects-migrations/) · [Limites du forfait gratuit](https://developers.cloudflare.com/durable-objects/platform/limits/)
