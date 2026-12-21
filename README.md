# Les potions de Meurtu

Un jeu vidéo 2D imaginé et dessiné par **Elena** (8 ans), fabriqué avec son papa.

On protège la nature contre **Meurtu**, une boule de poils au nez en petit pain qui casse tout la nuit. On ramasse des ingrédients, on fabrique des potions et on répare ce qu'il abîme.

## Technique

- Moteur : **Godot 4**, langage **GDScript**
- Version Web publiée automatiquement sur **GitHub Pages** à chaque push sur `main` (voir `.github/workflows/web.yml`)

## Démarrer

1. Installer Godot 4.8 (même version que `GODOT_VERSION` dans le workflow).
2. Ouvrir `project.godot` à la racine du dépôt (rendu **Compatibility**, preset d'export **« Web »** sans threads dans `export_presets.cfg`).

## Structure

| Chemin | Contenu |
|---|---|
| `assets/` | Les dessins d'Elena, prêts pour le jeu (voir `assets/README.md`) |
| `.github/workflows/web.yml` | Export Web et déploiement sur GitHub Pages |
| `docs/document-du-jeu.md` | Le document du jeu : idées décidées et choses à résoudre |
| `CLAUDE.md` | Décisions et conventions du projet |

Le document de conception complet (personnages, potions, règles, ce qui reste à décider) est dans [`docs/document-du-jeu.md`](docs/document-du-jeu.md).
