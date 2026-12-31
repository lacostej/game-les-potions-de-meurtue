# Les potions de Meurtue

Un jeu vidéo 2D imaginé et dessiné par **Elena** (8 ans), fabriqué avec son papa.

On protège la nature contre **Meurtue**, une boule de poils au nez en petit pain qui casse tout la nuit. On ramasse des ingrédients, on fabrique des potions et on répare ce qu'il abîme.

## Technique

- Moteur : **Godot 4**, langage **GDScript**
- Version Web publiée automatiquement sur **GitHub Pages** à chaque push sur `main` (voir `.github/workflows/web.yml`)

## Démarrer

1. Installer Godot 4.8 (même version que `GODOT_VERSION` dans le workflow).
2. Ouvrir `project.godot` à la racine du dépôt (rendu **Compatibility**, preset d'export **« Web »** sans threads dans `export_presets.cfg`).

## Jouer

- **Flèches** ou **ZQSD** (WASD sur un clavier QWERTY), ou la manette : se déplacer
- **Tab** : changer de personnage (la feuille ou la pastèque)
- **A** (Espace ou E) : agir : ramasser un ingrédient (un « A » apparaît tout près), vider le sac dans le coffre, ouvrir la table… ; **B** (Échap) : retour ; **X** (touche X) : boire ; **Y** (touche C) : lancer la potion choisie (rangée en bas : clic, touches 1 à 9, LB / RB)
- **P** ou **Échap** : pause ; **F11** : plein écran (ou les boutons en haut à droite)
- Sur tablette : joystick en bas à gauche, boutons X Y A B en bas à droite
- Marcher dans la porte de la maison pour entrer ; redescendre en bas de la pièce pour sortir
- Dans la maison, **cliquer sur la table** pour fabriquer des potions

## Mode test (godmode)

Actif quand on lance depuis l'éditeur Godot, avec `godot -- --godmode`, ou sur la version Web avec **`?godmode=true`** à la fin de l'adresse.

- **F1** : menu de test (pages du livre, ingrédients, cœurs, jour/nuit, aller dans la maison, traverser tout, vue de loin, **aller à un lieu**…)
- **Essai des lettres d'Elena** (menu F1) : une page qui montre les textes écrits avec ses lettres
- **Table** (menu F1) : l'écran de la table pour fabriquer les potions ; ou directement avec `?godmode=true&scene=table`
- **Peindre la carte** (menu F1, ligne « Carte ») : sur la carte, choisir un sol et peindre les cases (clic gauche ; clic droit = gomme). La carte peinte est gardée dans ce navigateur ; « Carte d'origine » revient à celle du jeu
- **M** : la **carte** de tout le monde ; un clic emmène le joueur à cet endroit
- Un bandeau en haut montre l'état de la partie (cœurs, sac, coffre, potions, pages…)
- Codes de triche à taper pendant le jeu : **POTIONS** (toutes les pages + ingrédients), **VOLE** (traverser tout), **NUIT**, **JOUR**, **COEUR**

## Tests

```
godot --headless --path . --script res://tests/test_deplacements.gd
godot --headless --path . --script res://tests/test_godmode.gd -- --godmode
godot --headless --path . --script res://tests/test_monde.gd -- --godmode
godot --headless --path . --script res://tests/test_carte_peinte.gd -- --godmode
godot --headless --path . --script res://tests/test_qui_bouge.gd -- --godmode
godot --headless --path . --script res://tests/test_combat.gd -- --godmode
godot --headless --path . --script res://tests/test_betises.gd -- --godmode
godot --headless --path . --script res://tests/test_echanges.gd -- --godmode
godot --headless --path . --script res://tests/test_peche.gd -- --godmode
godot --headless --path . --script res://tests/test_texte_elena.gd
godot --headless --path . --script res://tests/test_table.gd
godot --headless --path . --script res://tests/test_commandes.gd
godot --headless --path . --script res://tests/test_ramasser.gd
godot --headless --path . --script res://tests/test_potions.gd
godot --headless --path . --script res://tests/test_sauvegarde.gd
```

Captures d'écran (pour vérifier à l'œil, il faut un écran ou `xvfb-run`) :

```
xvfb-run godot --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture.gd -- --godmode /tmp
```

## Structure

| Chemin | Contenu |
|---|---|
| `assets/` | Les dessins d'Elena, prêts pour le jeu (voir `assets/README.md`) |
| `scenes/`, `scripts/` | Scènes et code GDScript |
| `data/monde.json` | Le monde entier (6 × 8 écrans) : zones du sol, chemins, objets, remplissage au hasard, lieux |
| `data/ecran_test.json` | Le premier écran test (utilisé par `tests/test_deplacements.gd`) |
| `data/potions.json` | Les 25 recettes (copie du document du jeu, pour le code) |
| `tests/` | Tests automatiques (exclus de l'export) |
| `.github/workflows/web.yml` | Export Web et déploiement sur GitHub Pages |
| `docs/document-du-jeu.md` | Le document du jeu : idées décidées et choses à résoudre |
| `CLAUDE.md` | Décisions et conventions du projet |

Le document de conception complet (personnages, potions, règles, ce qui reste à décider) est dans [`docs/document-du-jeu.md`](docs/document-du-jeu.md).
