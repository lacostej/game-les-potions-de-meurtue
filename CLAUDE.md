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
- `scenes/main.tscn` + `scripts/main.gd` : construit le monde à partir de `data/monde.json` et `assets/manifest.json` (objets dans un nœud Y-sort, origine = pieds). `fichier_donnees` permet de charger l'ancien `data/ecran_test.json` (les tests le font).
- **Le monde** (`data/monde.json`) : 6 × 8 écrans de 1920×1080. `zones` (rect ou ellipse, `sol` = dossier de `assets/sol`, `bloque`, `onde` = bords irréguliers), `chemins` (lignes épaissies ; la rivière bloque), `objets` (placés à la main), `remplir` (arbres, buissons, fleurs posés au hasard avec une `graine` fixe : le monde est toujours le même), `lieux` (pour le mode test). `scripts/sol.gd` dessine les sols (`Polygon2D` avec le fond répété) et les motifs (un `MultiMesh` par dessin). Les zones suivent la carte d'Elena (seulement pour l'idée générale).
- **Jour et nuit** : `Partie.clarte()` (1 = jour, 0 = nuit, 2 min de transition) ; `main.gd` teinte le monde avec un `CanvasModulate`. `scripts/horloge.gd` : horloge provisoire (en attendant l'interface d'Elena).
- **Textes** : `scripts/texte_elena.gd` (un `Control`) écrit n'importe quel texte avec les lettres d'Elena (`assets/lettres/`, `lettres.json`) : `texte`, `couleurs` (noms de la palette, une par lettre en boucle), `taille` (hauteur d'une majuscule), `contour`, `largeur_max` (retour à la ligne), `centre`, `meme_hauteur`. Recoloriage par le shader `scripts/texte_elena.gdshader` (il garde le `modulate` du nœud : on peut faire disparaître un texte en fondu) ; lettres accentuées composées (lettre + accent). Utiliser cet outil pour les textes du jeu plutôt qu'une police d'ordinateur. `outils/ecrire_elena.py` fait la même chose en Python (images fixes, aperçus).
- **Écran de la table** : `scripts/ecran_table.gd` (CanvasLayer, met le jeu en pause) : livre fermé → livre ouvert (liste + recette + « Choisir »), fiole et 4 ronds, page des ingrédients (cases de `CASE`, dessins tenus dans `ICONE`). Ouvert par un clic sur la table du rez-de-chaussée (`TABLE` dans `main.gd`), par le mode test, ou avec `scene=table` dans l'adresse.
- **Commandes** (`_creer_commandes` dans `main.gd`) : déplacements, et les boutons `agir` (A : Espace/E), `retour` (B : Échap), `boire` (X : X), `lancer` (Y : C), `pause` (P/Échap, Start), `plein_ecran` (F11). `scripts/commandes_tactiles.gd` : joystick et boutons X Y A B à l'écran (visibles sur écran tactile ; boutons = lettres d'Elena dans un cercle de leur couleur, A vert, B rouge, X bleu, Y jaune ; cercle de l'ordinateur en attendant celui d'Elena ; joystick provisoire). `scripts/ecran_pause.gd` : la pause. En haut à droite, deux ronds (`_bouton_rond`) : pause = « l l » (deux « l » minuscules, le « I » d'Elena a un point), plein écran = quatre « V » tournés vers les coins.
- **Ingrédients à ramasser** : `data/monde.json` (« ingredients » : id, zone ou rect, bord, quand = nuit/matin, nombre, repousse) ; `scripts/ingredients_monde.gd` les pose (graine fixe), montre le « A » et les ramasse (`Partie.ramasser`, `Partie.ramasses`, `Partie.temps`) ; l'ingrédient ramassé apparaît un moment au-dessus de la tête du joueur avec « +1 » (`montrer_au_dessus`, z_index absolu pour passer devant les arbres). Le coffre du rez-de-chaussée (`COFFRE` dans `main.gd`) : A y vide le sac (`Partie.vider_sac_dans_coffre`).
- **Potions** : `scripts/potions.gd` : rangée de potions (bas de l'écran), cœurs (haut à gauche), X boire / Y lancer (`utiliser`), effets dans `Partie.effets` (fin en `Partie.temps`), `Partie.pouvoirs`, `Partie.obstacles_casses` (kasso). `scripts/ecran_credits.gd` : les crédits (depuis la pause).
- **TexteElena** n'utilise pas `custom_minimum_size` (Godot ne le recalcule qu'à l'image suivante : la taille ne rétrécissait plus) : le placer à la main, pas dans un conteneur.
- **Forme de l'écran** : avec `canvas_items` + `expand`, l'écran peut être plus large que 1920 (téléphone) ou plus haut que 1080 (tablette). Placer ce qui est collé aux bords avec `get_viewport_rect().size` (commandes tactiles, rangée de potions, boutons du haut, horloge), pas avec 1920 × 1080. Les écrans par-dessus le jeu (table, livre ouvert, pause, crédits) sont dessinés pour 1920 × 1080 dans un nœud `_cadre` recentré à chaque image ; seul le fond sombre couvre tout l'écran.
- **Touches bloquées** : quand la fenêtre perd le clavier (onglet, fenêtre), `main.gd` relâche les touches de déplacement (sinon le joueur continue à marcher seul).
- `scenes/joueur.tscn` + `scripts/joueur.gd` : `CharacterBody2D`, caméra centrée, miroir, sautillement.
- Collisions (voir `docs/document-du-jeu.md` § 12) : eau, maison (bas du bâtiment), jardin, personnages bloquent ; arbres et sols ne bloquent pas. Personnages : capsule couchée de 90 % de la largeur et 50 % de la hauteur du dessin (`PERSO_LARGEUR`, `PERSO_HAUTEUR` dans `main.gd`) ; joueur : capsule couchée de 140 px aux pieds.
- **État de la partie** : autoload `Partie` (`scripts/partie.gd`) : sac, coffre, potions, pages du livre, chapeaux, cœurs, points, heure. Les scènes le lisent ; le mode test le modifie ; la sauvegarde l'écrira. Ne pas garder d'état de partie ailleurs.
- **Recettes** : `data/potions.json` (25 potions, identifiants d'ingrédients = noms des fichiers dans `assets/objets/ingredients/`). C'est une copie du document du jeu : quand une recette change dans le document, la changer aussi ici (le test vérifie que chaque ingrédient a son symbole).
- **Mode test** : autoload `Godmode` (`scripts/godmode.gd`). Actif seulement si `?godmode=true` dans l'adresse (Web), en version debug (éditeur) ou avec `-- --godmode`. F1 ouvre le menu (avec les lieux du monde), M la carte (clic = y aller), un bandeau montre l'état de la partie ; codes de triche POTIONS, VOLE, NUIT, JOUR, COEUR. Bouton « Essai des lettres d'Elena » pour voir l'outil de texte. Toute nouvelle mécanique doit pouvoir être testée depuis ce menu (ajouter un bouton).
- **Éditeur de carte** (mode test, « Peindre la carte ») : `scripts/carte_peinte.gd`, enfant de `Monde` entre le sol et les objets. Grille de cases de 120 px (96 × 72) ; sur la carte M, clic gauche = peindre le sol choisi (herbe, terre, désert, plage, eau, montagne, magie), clic droit = gomme. Les cases se dessinent par-dessus le sol d'origine (`draw_texture_rect_region` avec la région = la position dans le monde, pour que le fond se raccorde) avec leurs motifs. L'eau peinte bloque (`StaticBody2D` « EauPeinte », une forme par suite de cases) et cache les objets de `remplir` (méta `rempli`) et les ingrédients ; une zone ou rivière d'origine repeinte perd sa forme exacte et est remplacée par ses cases. Gardée dans `user://carte_peinte.json` (ce navigateur seulement) ; « Carte d'origine » l'efface. Ce n'est pas l'état de la partie (pas dans `Partie`).
- Les commandes sont créées dans le code (`_creer_commandes`) avec des touches *physiques* : WASD = ZQSD en AZERTY.
- Les `.json` sont inclus dans l'export (`include_filter`), `tests/` est exclu.
- Tester : `godot --headless --path . --script res://tests/test_deplacements.gd`, puis `test_texte_elena.gd`, `test_table.gd`, `test_commandes.gd`, `test_ramasser.gd` et `test_potions.gd`, et `test_godmode.gd`, `test_monde.gd` et `test_carte_peinte.gd` avec `-- --godmode` (la liste des tests est aussi dans `web.yml`). Pour voir le rendu : `tests/capture.gd` avec `xvfb-run` et `--rendering-driver opengl3` (voir README).

## Conventions
- Noms de fichiers en minuscules, sans accents, avec `_` (ex. `joueur/feuille_court.png`).
- Points d'appui et tailles des images dans `assets/manifest.json` ; utiliser le Y-sort.
- Langue du projet : français.
- **Le document du jeu `docs/document-du-jeu.md` est la référence** pour les règles et les décisions : le mettre à jour (dans une PR) quand une décision change.

## Dépendances
- Godot 4.8 (version fixée par `GODOT_VERSION` et le tag de l'image dans `.github/workflows/web.yml`, à garder identiques à l'éditeur).
- CI : image Docker `barichello/godot-ci`, `actions/upload-pages-artifact`, `actions/deploy-pages`.
- **Déploiement** : chaque push sur `main` lance les tests (job `tests` de `web.yml`) puis, s'ils passent tous, l'export et la publication. Les PR lancent seulement les tests. On peut pousser directement sur `main`.

## Problèmes connus / dette technique
- Plusieurs dessins au crayon sont pâles (maison, Goutu, Mailliau).
- **Un seul joueur** pour l'instant (décidé) ; le multijoueur est remis à plus tard (prévu : écran partagé, un sac par joueur, une maison commune).
