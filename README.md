# wifi42

Petit outil macOS qui mesure le temps passé connecté au Wi-Fi de 42 Paris
(par défaut le réseau `42Paris`) et l'affiche dans le terminal : un tableau de
bord à gauche, une animation (ASCII ou pixel art) tirée au hasard à droite, qui se termine
toujours en affichant ton temps du jour.

```
── 42Paris · jeudi 17/12 · 14:32 ──

aujourd'hui   6h12   09:41 → 14:32
▕███████████████████░░░░░▏ 77 %          █▀▀ █   ▀█ ▀▀█
                                         █▀█ █▀█  █  ▀█
7 jours      31h05   ▃▃ ▅▅ ▇▇ ██ ▂▂ ▁▁ ▆▆ ▀▀▀ ▀ ▀ ▀▀▀ ▀▀▀
                     11 12 13 14 15 16 17
décembre     52h40   9 j · moy. 5h51     6h12 / 8h00
```

## Fonctionnement

- `wifi42_tick.sh` est lancé **chaque minute** par launchd. Si le Mac est sur
  le bon réseau, il ajoute une ligne `AAAA-MM-JJ HH:MM` dans `wifi42.log`.
  Une ligne = une minute de présence.
- `wifi42_report.sh` lit ce journal et affiche le temps par jour ou par mois.
- `wifi42_watch.sh` affiche le tableau de bord et une animation :
  - **en-tête** : réseau actuel (vert si c'est le réseau suivi, rouge sinon),
    jour et heure ;
  - **aujourd'hui** : temps du jour, première et dernière minute, barre de
    progression vers 8h (jaune une fois les 8h atteintes) ;
  - **7 jours** : total et un petit histogramme par jour ;
  - **mois** : total (ajustements compris), nombre de jours, moyenne par jour.

## Installation

```sh
git clone <url-du-depot> wifi42
cd wifi42
./install.sh
```

`install.sh` crée l'agent `~/Library/LaunchAgents/com.wifi42.tick.plist` qui
pointe vers le dossier du dépôt, puis affiche les alias à ajouter dans
`~/.zshrc` :

```sh
alias wifi42="/chemin/vers/wifi42/wifi42_report.sh"
alias wifi42watch="/chemin/vers/wifi42/wifi42_watch.sh --live"
alias wifi42demo="/chemin/vers/wifi42/wifi42_watch.sh --demo"
```

Pour désinstaller : `./install.sh --remove` (le journal est gardé).

## Utilisation

| Commande | Effet |
|---|---|
| `wifi42` | temps de chaque jour |
| `wifi42 7` | les 7 derniers jours |
| `wifi42 -m` | total par mois (`-m 3` : les 3 derniers mois) |
| `wifi42watch` | tableau de bord en continu, une animation à chaque mise à jour (Ctrl+C pour quitter) |
| `wifi42demo` | enchaîne toutes les animations sans pause, puis recommence (Ctrl+C pour quitter) |
| `wifi42demo 30` | la même chose, en commençant à l'animation n° 30 |
| `wifi42_watch.sh 5` | un seul affichage, avec l'animation n° 5 |

`wifi42watch` se redessine quand le journal change (chaque minute de présence),
à chaque nouvelle minute hors du réseau, et quand la fenêtre change de taille.
Il utilise l'écran alternatif du terminal : rien ne défile, et l'écran est
rendu intact en quittant.

Il est prévu pour un petit panneau d'iTerm2 ou de VS Code (environ
10 lignes × 90 colonnes) : l'affichage s'adapte à la taille, et si une
animation ne tient pas, la suivante est essayée.

## Les animations

| N° | Animation | Déroulé |
|---|---|---|
| 1 | Fusée | elle décolle, sort par le haut, puis repasse à l'horizontale en dévoilant ton temps |
| 2 | Mug | la vapeur monte, il tremble, se fissure au milieu, se fend en deux sur ton temps ; les moitiés tombent sur le côté et le café se renverse |
| 3 | Escargot | il sort à droite puis revient en déroulant ton temps derrière lui |
| 4 | Voilier | il heurte un iceberg, le mât casse, il coule (avant, milieu, arrière), puis la voile ressort avec ton temps |
| 5 | Machine à sous | guirlande et enseigne ; les rouleaux s'arrêtent sur ton temps ; pièces au-delà de 8h |
| 6 | Chat | il bondit sur une pelote qui roule et écrit ton temps en laine |
| 7 | Glouton | en pixel art : un monstre à cornes jaune mange des bits, avale un grain de café et chasse le bug, puis dévoile ton temps |
| 8 | Blocs | des blocs de couleur tombent et écrivent ton temps |
| 9 | Pluie de code | défilement sans fin jusqu'à la minute suivante, ton temps au milieu |
| 10 | Feu d'artifice | un bouquet (deux au-delà de 8h), puis ton temps |
| 11 | Pong | échange de 3 à 11 coups, tirs directs ou à rebonds, vitesse au hasard ; « BUT ! » puis ton temps |
| 12 | Aquarium | poissons et bulles |
| 13 | Tetrominos | des pièces de 4 cases tombent dans un ordre au hasard et construisent ton temps |
| 14 | Akita | en pixel art : il rapporte l'os, la main le lance, il revient en tirant ton temps |
| 15 | Duel sous la lune | en pixel art : deux rōnin (indigo et cramoisi) sous la pleine lune ; éclair, le vaincu s'écroule, le vainqueur rengaine |
| 16 | Duel avec ton image | comme le 15, avec une image de ton choix (voir plus bas) ; sautée si aucune image n'est convertie |

### Les mêmes en pixel art, en 4 styles (17 à 48)

Les animations 1 à 6, 11 et 12 sont refaites en pixel art (couleur 24 bits),
chacune dans 4 styles. Le code est dans `wifi42_pixel.sh`.

| Style | Rendu |
|---|---|
| Glouton | couleurs vives et plates, contour noir, arène encadrée avec un titre et un score |
| Akita | couleurs naturelles, ombres simples, contour brun |
| Lune | la nuit : lune, étoiles, couleurs au clair de lune |
| Réaliste | ciel de crépuscule en dégradé, collines, reflets en haut et ombres en bas de chaque sprite |

| Animation | Glouton | Akita | Lune | Réaliste |
|---|---|---|---|---|
| Fusée | 17 | 18 | 19 | 20 |
| Mug | 21 | 22 | 23 | 24 |
| Escargot | 25 | 26 | 27 | 28 |
| Voilier | 29 | 30 | 31 | 32 |
| Machine à sous | 33 | 34 | 35 | 36 |
| Chat | 37 | 38 | 39 | 40 |
| Pong | 41 | 42 | 43 | 44 |
| Aquarium | 45 | 46 | 47 | 48 |

## Réglages

- **Réseau suivi** : variable `WIFI42_SSID` (défaut `42Paris`). Comme le tick
  est lancé par launchd, ajoute-la dans le plist (`EnvironmentVariables`) si
  tu veux un autre réseau.
- **Dossier des données** : variable `WIFI42_DIR` (défaut : le dossier des
  scripts).
- **Ajustements manuels** : copie `wifi42_ajustements.exemple.txt` en
  `wifi42_ajustements.txt` pour ajouter du temps non mesuré à un mois
  (format `AAAA-MM minutes commentaire`). Il est compté dans les totaux du
  mois, pas dans les moyennes.

- **Image du duel n° 16** : `./wifi42_image.py ton_image.png` convertit le
  personnage d'une image PNG (sur fond uni) en pixels dans `wifi42_image.txt`
  (exclu du dépôt). Son adversaire est la même image, retournée et recolorée.

## Prérequis et limites

- macOS, bash 3.2 (celui du système), `awk`, `sed`.
- Le nom du réseau est lu avec `networksetup -getairportnetwork en0`. Sur les
  versions récentes de macOS (Sonoma et après), cette commande peut ne plus
  donner le nom du réseau sans autorisation de localisation : le suivi ne
  compte alors plus rien.
- Les animations utilisent des caractères Unicode (blocs `▀ █ ▄`) ; les
  animations en pixel art utilisent aussi la couleur 24 bits (iTerm2, VS Code, Terminal récent).
- Les images de chaque animation sont calculées avant d'être jouées : le
  démarrage prend de quelques centièmes de seconde à environ 2 secondes
  (jusqu'à 3 secondes pour un long échange de pong en pixel art).
- `wifi42.log` et `wifi42_ajustements.txt` sont des données personnelles :
  ils sont exclus du dépôt par `.gitignore`.
