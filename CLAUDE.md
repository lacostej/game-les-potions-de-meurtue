# CLAUDE.md

## Projet
Jeu 2D vu du dessus imaginé par Elena (8 ans) et fabriqué avec son père (Jerome). Toutes les images viennent des dessins d'Elena : ne jamais générer d'images « à la place » des siennes. Le travail technique (détourage, mise à l'échelle, assemblage) est permis.

## Décisions d'architecture
- **Godot 4 + GDScript.** GDScript plutôt que C#, parce que l'export Web de Godot 4 ne gère pas encore C#.
- **Web d'abord** : GitHub Pages, rendu Compatibility, export **sans threads**. GitHub Pages ne permet pas les en-têtes COOP/COEP, et ce mode marche aussi sur Safari et iPad.
- **Caméra** : le personnage reste au milieu de l'écran (comme Among Us). Dans la maison, une pièce par écran avec la caméra fixe.
- **Entrer dans un bâtiment** : transition en fondu au noir.
- **Sprites** : un seul côté dessiné, `flip_h` pour l'autre. Poses : assis / debout / court (les monstres : debout / court). Courir = petit sautillement.
- **Sol** : `fond.png` raccordable plus des motifs posés au hasard (voir `assets/README.md`).

## Structure du code
- `scenes/main.tscn` + `scripts/main.gd` : construit l'écran à partir de `data/ecran_test.json` et `assets/manifest.json` (objets dans un nœud Y-sort, origine = pieds).
- `scenes/joueur.tscn` + `scripts/joueur.gd` : `CharacterBody2D`, caméra centrée, miroir, sautillement.
- Collisions (voir `docs/document-du-jeu.md` § 12) : eau, maison (bas du bâtiment), jardin, personnages bloquent ; arbres et sols ne bloquent pas. Personnages : capsule couchée de 90 % de la largeur et 50 % de la hauteur du dessin (`PERSO_LARGEUR`, `PERSO_HAUTEUR` dans `main.gd`) ; joueur : capsule couchée de 140 px aux pieds.
- **État de la partie** : autoload `Partie` (`scripts/partie.gd`) : sac, coffre, potions, pages du livre, chapeaux, cœurs, points, heure. Les scènes le lisent ; le mode test le modifie ; la sauvegarde l'écrira. Ne pas garder d'état de partie ailleurs.
- **Recettes** : `data/potions.json` (25 potions, identifiants d'ingrédients = noms des fichiers dans `assets/objets/ingredients/`). C'est une copie du document du jeu : quand une recette change dans le document, la changer aussi ici (le test vérifie que chaque ingrédient a son symbole).
- **Mode test** : autoload `Godmode` (`scripts/godmode.gd`). Actif seulement si `?godmode=true` dans l'adresse (Web), en version debug (éditeur) ou avec `-- --godmode`. F1 ouvre le menu ; codes de triche POTIONS, VOLE, NUIT, JOUR, COEUR. Toute nouvelle mécanique doit pouvoir être testée depuis ce menu (ajouter un bouton).
- Les commandes sont créées dans le code (`_creer_commandes`) avec des touches *physiques* : WASD = ZQSD en AZERTY.
- Les `.json` sont inclus dans l'export (`include_filter`), `tests/` est exclu.
- Tester : `godot --headless --path . --script res://tests/test_deplacements.gd` et `godot --headless --path . --script res://tests/test_godmode.gd -- --godmode`.

## Conventions
- Noms de fichiers en minuscules, sans accents, avec `_` (ex. `joueur/feuille_court.png`).
- Points d'appui et tailles des images dans `assets/manifest.json` ; utiliser le Y-sort.
- Langue du projet : français.
- **Le document du jeu `docs/document-du-jeu.md` est la référence** pour les règles et les décisions : le mettre à jour (dans une PR) quand une décision change.

## Dépendances
- Godot 4.8 (version fixée par `GODOT_VERSION` et le tag de l'image dans `.github/workflows/web.yml`, à garder identiques à l'éditeur).
- CI : image Docker `barichello/godot-ci`, `actions/upload-pages-artifact`, `actions/deploy-pages`.

## Problèmes connus / dette technique
- Plusieurs dessins au crayon sont pâles (maison, Goutu, Mailliau).
- **Un seul joueur** pour l'instant (décidé) ; le multijoueur est remis à plus tard (prévu : écran partagé, un sac par joueur, une maison commune).
