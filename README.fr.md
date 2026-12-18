<p align="center"><img src="docs/AppIcon.png" width="160" alt="Icône KeyLink"></p>

# KeyLink

> 🧟 Façon Frankenstein : **des mains toutes neuves**, un vieux corps.

Une app de barre de menus qui fait marcher les claviers externes sur ton Mac :

- **Claviers Apple plus récents que macOS** : luminosité, volume, lecture et Mission Control remarchent.
- **Autres marques (claviers Windows ou Linux)** : un preset est deviné d'après le fabricant, puis la rangée du haut, ⌃ ⌥ ⌘ et quelques autres touches se changent.

Par Lucas Aymard · version 0.1.0 · prototype sans garantie · interface en français et en anglais · sans lien avec Apple.

🇬🇧 [English](README.md) · 🇫🇷 **Français**

## Installation

1. Télécharge **KeyLink-x.y.z.dmg** dans la [dernière version](https://github.com/lucasaym/keylink/releases/latest) et ouvre-le.
2. Glisse **KeyLink** dans Applications et ouvre-le.
3. Clique sur **Activer** dans le panneau pour l'ouvrir avec la session : macOS oublie la réparation au redémarrage.

**Premier lancement.** L'app n'est pas encore notarisée par Apple : macOS la bloque une fois.
- macOS 15 Sequoia ou plus récent : ouvre l'app, clique sur *Terminé*, puis va dans *Réglages Système › Confidentialité et sécurité* et clique sur **Ouvrir quand même**.
- macOS 14 ou plus ancien : clic droit sur l'app, *Ouvrir*, puis *Ouvrir* encore.

Il faut macOS 12.3 ou plus récent, Intel ou Apple silicon.

**Autorisations.** Aucune pour la rangée du haut. La touche Fn, en option, demande *Surveillance de l'entrée* ; KeyLink ne demande à macOS que la touche Fn, jamais ce que tu tapes.

## Pourquoi la rangée du haut ne marche plus

Les Magic Keyboard récents envoient de simples F1 à F12, et macOS les transforme en luminosité ou en volume. Il ne le fait que si le pilote du clavier fournit une table nommée `FnFunctionUsageMap`. Un macOS plus ancien que le clavier n'a pas cette table : F11 reste F11.

KeyLink cherche cette table pour chaque clavier Apple. Quand elle manque, il pose les bonnes touches (`UserKeyMapping`, le mécanisme derrière l'outil `hidutil` d'Apple). Pas d'extension système, pas de mot de passe administrateur, et quitter KeyLink remet tout comme avant.

## Autres marques

Un clavier n'annonce ni ses icônes ni l'ordre de ses touches : KeyLink devine, et tu changes le résultat, clavier par clavier.

| Preset | Choisi d'office pour |
|---|---|
| Apple | Claviers Apple, et marques sans disposition connue de KeyLink |
| Logitech | Logitech |
| ThinkPad | Lenovo |
| PC multimedia | Quelques claviers sans marque |

- **⌃ ⌥ ⌘** suivent l'ordre d'un Mac par défaut (⌘ près de la barre d'espace), sauf si tu les as déjà réglées dans macOS. Il y a aussi les habitudes Windows (Ctrl + C copie) ou aucun changement.
- **Les touches < et @** des claviers européens peuvent être échangées.
- **Fn** reste en général interne à ces claviers, donc KeyLink ne la voit pas : passe des touches multimédias à F1-F12 dans le panneau ou par un clic droit sur l'icône de la barre de menus.

## Intel ou Apple silicon

C'est macOS qui décide de la réparation, pas la puce. La puce décide du conseil :

| Mac | Ce que fait KeyLink |
|---|---|
| Intel qui ne peut pas installer le macOS demandé par le clavier | Réparation durable ; Touch ID ne peut pas marcher |
| Intel qui le peut | Répare et propose la mise à jour |
| Apple silicon sous un macOS plus ancien | Répare et propose la mise à jour, qui active aussi Touch ID |
| macOS connaît déjà le clavier | Rien |

## Testé jusqu'ici

iMac 5K 2015 (Intel, macOS 12.7.6) avec un Magic Keyboard USB-C à pavé numérique. Les codes de luminosité et de volume y ont été confirmés. Les presets des autres marques viennent des guides des fabricants et n'ont pas encore été essayés sur de vrais claviers : [dis-moi](https://github.com/lucasaym/keylink/issues) ce qui ne correspond pas au tien.

## Développement

Les Command Line Tools suffisent (`xcode-select --install`), sans projet Xcode :

```bash
bash build.sh --install                      # ce Mac
bash build.sh --deploy moi@mon-imac.local    # un autre Mac, par SSH
```

`KeyLink.app/Contents/MacOS/KeyLink --diagnose` décrit les claviers connectés sans rien changer. Le reste est dans la [version anglaise](README.md#development).

## Licence

MIT, voir [LICENSE](LICENSE). © 2026 Lucas Aymard.
