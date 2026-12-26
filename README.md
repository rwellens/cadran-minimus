# Minimus

Minimus est un cadran Garmin Connect IQ pour les écrans AMOLED de 416 px de l'epix Pro (Gen 2) 47 mm et de la fēnix 8 43 mm. Il reprend le code de [Mandarine](https://github.com/rwellens/mandarine), dérivé d'[Arc solaire](https://github.com/rwellens/arc-solaire). Le petit robot jaune tient la pancarte de batterie.

## Jour et nuit

<p align="center">
  <img src="docs/jour.jpg" width="340" alt="Minimus de jour : ampoule allumée sur l'arc, robot éveillé qui tient la batterie">
  <img src="docs/nuit.jpg" width="340" alt="Minimus de nuit : ampoule éteinte, robot endormi avec son bonnet">
</p>
<p align="center"><em>Rendus de conception : le jour (à gauche) et après le coucher du soleil (à droite).</em></p>

- **Jour** : l'ampoule allumée suit l'arc multicolore du lever au coucher du soleil.
- **Nuit** : le robot s'endort avec son bonnet, l'ampoule s'éteint et parcourt l'arc lilas du dernier coucher au prochain lever, sous quelques étoiles.
- **Lever et coucher** se reconnaissent à la hauteur du soleil, pas seulement à la couleur : bien sorti le matin, enfoncé dans l'horizon le soir.
- **Toujours allumé** : fond noir, sans illustration, un cercle jaune à la place de l'ampoule, léger décalage chaque minute contre le marquage.
- Sans position connue, l'ampoule disparaît et les horaires indiquent `--:--`.

## Données

Le cadran affiche la fréquence cardiaque, les étages gravis, les pas, le temps de récupération et la batterie. Pour les horaires solaires, il utilise la position météo si elle a moins de trois heures, sinon le GPS d'activité s'il a bougé, sinon la dernière position enregistrée. Le calcul est refait toutes les 30 minutes, pour suivre un trajet.

## Illustrations

Générées par ChatGPT (`image_gen` de Codex), PNG à fond transparent dans `design/assets`, réduites dans `resources/drawables` pour l'écran de 416 px :

| Fichier | Taille | Source |
|---|---|---|
| `robot.png`, `robot_nuit.png` | 166 × 116 | `robot.png`, `robot-nuit.png`, même découpe : la pancarte tombe au même pixel |
| `bulb.png`, `bulb_nuit.png` | 30 × 44 | `ampoules.png` (allumée, éteinte) |
| `sunrise.png`, `sunset.png` | 34 × 28 | `soleils.png`, horizon à la même hauteur |
| `heart.png`, `floors.png`, `steps.png`, `recovery.png` | 24 à 26 px de haut | `icones.png`, découpées par `tools/slice-icons` |

## Construire

1. Sur macOS, installer Java et le SDK Connect IQ avec les profils des montres visées.
2. Lancer `./build.sh` pour l'epix ou `./build.sh fenix843mm` pour la fēnix. Le script crée la clé de signature au premier lancement et produit `bin/Minimus.prg`.

## Installer sur la montre

Brancher la montre en USB, copier `bin/Minimus.prg` dans `GARMIN/Apps/` en mode MTP, puis débrancher la montre et choisir Minimus dans les cadrans. Cette version reste à tester sur montre.

## Auteurs et licence

Code adapté avec Claude Code et Codex. Illustrations réalisées avec ChatGPT. Le code et les illustrations sont sous [licence MIT](LICENSE).
