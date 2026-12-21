# Les potions de Meurtu

Un jeu vidéo 2D imaginé et dessiné par **Elena** (8 ans), fabriqué avec son papa.

On protège la nature contre **Meurtu**, une boule de poils au nez en petit pain qui casse tout la nuit. On ramasse des ingrédients, on fabrique des potions et on répare ce qu'il abîme.

## Technique

- Moteur : **Godot 4**, langage **GDScript**
- Version Web publiée automatiquement sur **GitHub Pages** à chaque push sur `main` (voir `.github/workflows/web.yml`)

## Démarrer

1. Installer Godot 4.8 (même version que `GODOT_VERSION` / `GODOT_STATUS` dans le workflow).
2. Créer le projet à la racine du dépôt (`project.godot`) avec le rendu **Compatibility**.
3. Ajouter un preset d'export **« Web »** (Projet → Exporter), avec **Thread Support désactivé**, et commiter `export_presets.cfg`.
4. Dans GitHub : Settings → Pages → Source : **GitHub Actions**.

## Structure

| Chemin | Contenu |
|---|---|
| `assets/` | Les dessins d'Elena, prêts pour le jeu (voir `assets/README.md`) |
| `.github/workflows/web.yml` | Export Web et déploiement sur GitHub Pages |
| `CLAUDE.md` | Décisions et conventions du projet |

Le document de conception complet (personnages, potions, règles) est dans le projet Claude « Jeu video avec Elena ».
