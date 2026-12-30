# Images du jeu

Tous les dessins sont d'Elena. Ils ont été photographiés, puis détourés et nettoyés par Claude.

## Organisation

| Dossier | Contenu |
|---|---|
| `personnages/joueur/` | La pastèque et la feuille : `assis`, `debout`, `court` |
| `personnages/meurtue/` | Meurtue : `debout`, `court`, `lance` (il lance une potion) |
| `personnages/monstres/` | Caspied (forêt), Mailliau (magie), Scorpio (désert), Goutu (eau), Caibu (montagne) |
| `personnages/gentils/` | Noï, Plana, Labo, Patata, Casrol, Cascoutau, l'ours (`ours_content` : avec ses cœurs et le pot de miel, après une caresse) |
| `personnages/animaux/` | Oiseau et hibou (posés et `_vole`), escargot |
| `decor/` | Arbres, arbuste, maisons (dont la grotte de l'ours), poké-coffre, nénuphar, tronc ; `decor/fleurs/` : petites fleurs ; `decor/obstacles/` : rocher, mur |
| `objets/ingredients/` | Icônes d'ingrédients (128 px max) |
| `objets/potions/` | Les 5 flacons de catégorie (160 px max) ; `potion_meurtue` (la potion orange que lance Meurtue) |
| `objets/nourriture/` | Ce qui se mange (poisson mort, saumon grillé dans la poêle) |
| `objets/peche/` | La canne à pêche et le poisson vivant (pas encore utilisés) |
| `objets/papiers/` | `papier_monstre` : le papier que donne chaque monstre (pas encore utilisé) |
| `lettres/` | Les lettres d'Elena (une image par caractère, majuscules à 200 px de haut ; le w minuscule est le W en petit, le tréma deux points) + `lettres.json` : ligne d'écriture de chaque caractère, accents, espace, palette de 12 couleurs. Aperçu : `python3 outils/ecrire_elena.py` |
| `interface/livre_ouvert.png` | Le livre ouvert, deux pages blanches (1600 px de large) |
| `interface/sac.png`, `interface/fiole_vide.png` | Le sac (200 px de haut) et la fiole vide (400 px, l'intérieur est blanc comme du verre) |
| `interface/coeur_plein.png`, `coeur_demi.png`, `coeur_vide.png` | Les cœurs (128 px de haut) |
| `interface/livre_page_de_garde.png` | La page de garde du livre des potions (1200 px de haut, sans le titre) |
| `objets/chapeau_noir.png` | Le chapeau des gentils (à poser sur les têtes) |
| `ecrans/titre.png` | Le titre et ses petits dessins (1600 px de large) |
| `ecrans/chargement.png` | L'écran de chargement (1920×1080, fond noir) : le titre d'Elena et « Par Elena » (réglé dans `project.godot`, `boot_splash`) |
| `sol/<zone>/` | `fond.png` (raccordable) et `motifs/*.png` (motifs à répartir au hasard) |
| `sol/plage/` | La plage : le fond et les vagues de sable du désert, sans les cactus (motifs 000, 001, 002, 006, 007 du désert) |
| `interieur/` | `rez_de_chaussee.png`, `etage.png`, `grotte_ours.png` (1600 px de large, une pièce par écran) ; `interieur/meubles/` : la cheminée (380 px de haut) et la bibliothèque (300 px), pour l'étage |
| `reference/` | `ecran_test.png` : maquette d'un écran autour de la maison |
| `manifest.json` | Taille et point d'appui de chaque image |

## Conventions

- **PNG avec transparence**, sauf `sol/*/fond.png` et `interieur/*.png` (opaques).
- **Une seule échelle** pour tout le monde, pensée pour une fenêtre de 1920×1080 :

  | Type | Hauteur environ |
  |---|---|
  | joueur debout | 200 px |
  | monstres | 170 px |
  | Meurtue | 240 px |
  | gentils | 180 px |
  | animaux | 70–150 px |
  | rocher, mur | 170–200 px |
  | arbres | 300–380 px |
  | maisons | 480–520 px |

  Pour un même personnage, les poses ont la même taille de corps.
- **Un seul côté est dessiné.** Pour l'autre sens, utiliser `flip_h` dans Godot.
- **Point d'appui (`pieds`)** : `[x, y]` en pixels dans l'image, au milieu et en bas des pieds. Dans Godot, régler l'`offset` du `Sprite2D` pour que ce point soit à l'origine du nœud, puis activer le **Y-sort** pour que les personnages passent devant ou derrière les arbres.
- **Le sol** : remplir la zone en répétant `fond.png` (`texture_repeat`), puis poser les `motifs/` au hasard. `densite_par_pixel` dans le manifeste donne combien en mettre : nombre = densité × surface en pixels. Les motifs de l'eau sont un peu trop denses, multiplier par environ 0,5.
- **Courir avec un seul dessin** : faire sautiller légèrement le sprite (quelques pixels, environ 8 fois par seconde).

## Limites connues

- La grotte de l'ours : l'intérieur de l'entrée est transparent (on voit le sol du jeu). Le gris derrière les rayures vient du sol `montagne` d'Elena ; une fine bande blanche reste sous les petites piques. L'intérieur `grotte_ours.png` est assemblé à partir du dessin (fond gris de la montagne, lit, étagère avec le miel) ; l'ours est à placer à part.
- Dans `ecrans/titre.png`, le tiret de « MEUR-TUE » est enlevé et « TUE » rapproché : le titre s'écrit **Meurtue**, en un seul mot.
- La cheminée verte d'Elena est posée sur le toit de `decor/maison_joueur.png` (à la place de l'orange) ; l'image a grandi vers le haut, les pieds n'ont pas bougé.
- Le hibou et l'oiseau posés ont été redressés (les dessins étaient penchés) ; le nénuphar a son point d'appui au milieu (il est posé à plat sur l'eau).
- La maison du joueur et les monstres Goutu et Mailliau sont au crayon de couleur, donc plus pâles. Elena les refera peut-être au feutre.
- Les photos d'origine ne sont pas dans le dépôt (trop lourdes).
