# TrackpadPlus

Une petite app de barre de menus qui donne de nouvelles fonctions aux bords et aux coins du trackpad de ton Mac.

| Geste (un seul doigt) | Action |
|---|---|
| Glisser sur le bord gauche | Luminosité |
| Glisser sur le bord droit | Volume |
| Tapoter le coin en haut à droite | Couper / remettre le son |
| Tapoter le coin en haut à gauche | Lecture / pause |

## Installer

Il faut macOS 13 ou plus récent.

1. Télécharge [TrackpadPlus.dmg](https://github.com/Loren844/TrackpadPlus/releases/latest/download/TrackpadPlus.dmg).
2. Ouvre-le et glisse **TrackpadPlus** dans **Applications**.
3. Lance l'app depuis Applications. macOS la bloque la première fois, parce qu'elle n'est pas validée par Apple (il faut un compte développeur payant). Ferme le message, puis va dans **Réglages Système > Confidentialité et sécurité**, descends jusqu'au message sur TrackpadPlus et clique sur **Ouvrir quand même**.
4. Accepte la demande **Accessibilité** (Réglages Système > Confidentialité et sécurité > Accessibilité).

L'icône apparaît dans la barre de menus. Tu peux y régler la vitesse des glissements et la largeur des bords, couper les gestes et ouvrir l'app au démarrage.

## Questions

**Pourquoi l'autorisation Accessibilité ?** Pour simuler la touche lecture/pause et pour éviter qu'un appui dans un coin clique aussi sous le pointeur. Le volume, la luminosité et le mute marchent sans. L'app ne se connecte pas à Internet et n'enregistre rien d'autre que ses réglages.

**Un geste ne se déclenche pas.** Il doit commencer au bord ou dans le coin, avec un seul doigt sur le trackpad. Les gestes sont aussi bloqués une demi-seconde après chaque frappe au clavier. Sinon, essaie « Redétecter le trackpad » dans le menu.

**Lecture/pause ne fait rien.** C'est voulu quand aucune app n'a de média en cours ou en pause : sinon macOS ouvrirait Musique.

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

L'app utilise deux frameworks privés d'Apple, `MultitouchSupport` et `DisplayServices`, et interroge `MediaRemote` pour savoir si un média est en cours. Une mise à jour de macOS peut donc la casser.
