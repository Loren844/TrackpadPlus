# TrackpadPlus

Une petite app de barre de menus qui donne de nouvelles fonctions aux bords et aux coins du trackpad de ton Mac.

| Geste (un seul doigt) | Action |
|---|---|
| Glisser sur le bord gauche | Luminosité |
| Glisser sur le bord droit | Volume |
| Tapoter le coin en haut à droite | Couper / remettre le son |
| Tapoter le coin en haut à gauche | Lecture / pause |
| Glisser vers la gauche sur le bord du haut | Morceau précédent |
| Glisser vers la droite sur le bord du haut | Morceau suivant |

## Installer

Il faut macOS 13 ou plus récent.

1. Télécharge [TrackpadPlus.dmg](https://github.com/Loren844/TrackpadPlus/releases/latest/download/TrackpadPlus.dmg).
2. Ouvre-le et glisse **TrackpadPlus** dans **Applications**.
3. Lance l'app depuis Applications. macOS la bloque la première fois, parce qu'elle n'est pas validée par Apple (il faut un compte développeur payant). Ferme le message, puis va dans **Réglages Système > Confidentialité et sécurité**, descends jusqu'au message sur TrackpadPlus et clique sur **Ouvrir quand même**.
4. Accepte de préférence la demande **Accessibilité** (Réglages Système > Confidentialité et sécurité > Accessibilité).

L'icône apparaît dans la barre de menus. Tu peux y régler la vitesse des glissements et la largeur des bords, couper les gestes et ouvrir l'app au démarrage.

## Mises à jour

À partir de la version 1.2, l'app se met à jour toute seule : elle vérifie au lancement puis toutes les 6 heures, installe la nouvelle version et se relance. Tu peux couper ça dans le menu, ou chercher une mise à jour à la main. Si tu as la 1.0 ou la 1.1, installe la 1.2 à la main une dernière fois.

Après une mise à jour, macOS oublie l'autorisation Accessibilité. Tout continue de marcher, sauf la protection contre les clics dans les coins. Pour la remettre, retire TrackpadPlus de la liste Accessibilité avec « − », puis rajoute-le.

## Questions

**Pourquoi l'autorisation Accessibilité ?** Seulement pour éviter qu'un appui dans un coin clique aussi sous le pointeur. Tout le reste marche sans.

**L'app envoie-t-elle des données ?** Non. Elle se connecte uniquement à GitHub pour chercher les mises à jour, et n'enregistre que ses réglages.

**Un geste ne se déclenche pas.** Il doit commencer au bord ou dans le coin, avec un seul doigt sur le trackpad. Les gestes sont aussi bloqués une demi-seconde après chaque frappe au clavier. Sinon, essaie « Redétecter le trackpad » dans le menu.

**Lecture/pause ou le changement de morceau ne fait rien.** C'est voulu quand aucune app n'a de média en cours ou en pause : sinon macOS ouvrirait Musique.

**Sur YouTube, la vidéo avance ou recule de 10 secondes.** YouTube n'accepte « suivant » et « précédent » que dans une playlist. Sur une vidéo seule, l'app avance ou recule de 10 secondes à la place.

**Le volume ne change pas sur un écran externe.** Certaines sorties HDMI ne se règlent pas par logiciel. La luminosité concerne l'écran intégré.

**Désinstaller.** Décoche « Ouvrir au démarrage », quitte l'app, puis mets-la à la corbeille.

## Compiler

Avec Xcode installé :

```bash
swift test      # teste la reconnaissance des gestes
./build.sh      # crée build/TrackpadPlus.app
./make-dmg.sh   # crée dist/TrackpadPlus.dmg
```

`TrackpadPlus --diagnostic` vérifie l'accès au trackpad, au volume et à la luminosité.

L'app utilise deux frameworks privés d'Apple, `MultitouchSupport` et `DisplayServices`, et commande la musique avec `MediaRemote`. Une mise à jour de macOS peut donc la casser.
