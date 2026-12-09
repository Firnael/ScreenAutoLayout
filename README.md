<img src="logo.png" alt="" width="96" align="right">

# ScreenAutoLayout

Addon WoW (Forever 1.60, retail 12.0) qui passe tout seul à la disposition Edit Mode choisie pour l'écran utilisé : une disposition pour le Mac, une pour le Steam Deck, une pour le 34" ultrawide.

## Utilisation

- `/sal` (ou Options > AddOns > ScreenAutoLayout) : choisir la disposition de l'écran actuel. Le choix est appliqué tout de suite et retenu.
- À chaque connexion et à chaque changement de résolution, la disposition de l'écran est appliquée. En combat, elle attend la fin du combat.
- Un écran sans disposition choisie donne une ligne dans le chat, une seule fois. « Ne rien changer » le fait taire.
- Une disposition changée à la main reste en place jusqu'à la prochaine connexion ou au prochain changement d'écran.
- `/sal debug` : résolution détectée, dispositions connues et choix enregistré.

## Fonctionnement

- Un écran, c'est sa résolution physique (`GetPhysicalScreenSize()`, par ex. `3440x1440`). Deux écrans de même résolution partagent donc leur disposition.
- Les dispositions sont retrouvées par leur nom (leur numéro change quand on en crée ou supprime une). Renommer une disposition oblige à la rechoisir.
- Les choix sont dans `ScreenAutoLayoutDB` (SavedVariables), propres à chaque machine. Les dispositions, elles, sont stockées par Blizzard pour le compte.

Inspiré de [DynamicUI](https://github.com/kwilliams1987/DynamicUI) et [DeviceLayoutPreset](https://github.com/Mctalian/DeviceLayoutPreset) (MIT).

## Installation

Lien symbolique depuis le dossier AddOns :

```sh
ln -s ~/git/perso/wow-addons/screen-auto-layout "/Applications/World of Warcraft/_forever_/Interface/AddOns/ScreenAutoLayout"
```

## Licence

MIT, voir [LICENSE](LICENSE).
