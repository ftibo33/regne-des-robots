# Le règne des robots

Des tortues [CC:Tweaked](https://tweaked.cc/) qui apprennent à se débrouiller seules dans Minecraft.

Au départ, une seule tortue pionnière avec quelques ressources. Elle construit les machines primitives (fours, etc.), un ordinateur central, une petite usine à tortues, puis une constellation GPS. Les tortues récoltent les ressources, fabriquent des tortues de relève, et à terme fondent de nouvelles colonies loin de la première base. Le but : voir jusqu'où des machines peuvent s'autogérer, se dupliquer et façonner leur monde, avec une instance du jeu ouverte 24/7.

L'ébauche complète du projet est dans [docs/ebauche.md](docs/ebauche.md). Pour démarrer une partie : [docs/installation.md](docs/installation.md).

## Où on en est

| Étape | État |
|---|---|
| 1. Tortue pionnière : carrière, tri, retour à la base, reprise après redémarrage | Brique 1 validée en jeu ; mise à jour par `maj` |
| 2. Machines primitives (fours, transformation des ressources) | Atelier de 4 fours et récolte du sable de surface validés en jeu |
| 3. Ordinateur central | Fabriqué et posé par la pionnière, programme `central` (registre des tortues, actif avec un modem sans fil) ; testé au simulateur, à tester en jeu |
| 4. Usine à tortues | `pionniere tortue` : la pionnière fabrique une Mining Turtle et la pose derrière le lecteur, la disquette l'installe (rôle `fermiere`) ; validé en jeu le 20 déc. La fermière cultive les perles d'Ender Tendril dans une salle sous la base ; testé au simulateur, à tester en jeu |
| 5. Constellation GPS | À faire |
| 6. Récolte des ressources | À faire |
| 7. Tortues de relève | À faire |
| Plus tard : colonies, routeur de communication | Idées |

## Environnement

| Élément | Version |
|---|---|
| Minecraft Java | 1.21.1 |
| NeoForge | 21.1.268 |
| CC:Tweaked | 1.122.0 |
| Advanced Peripherals | 0.7.62b (Chunky Turtle : charge les chunks autour de la tortue) |
| Chunky | 1.4.23 (prégénération du monde) |
| Mekanism | 10.7.19 (pour la base perso ; les tortues jettent ses minerais) |
| spark | 1.10.97 (profilage du serveur) |

Monde en difficulté Paisible (pas de mobs). Le jeu tourne en anglais, donc les noms d'items dans le code sont les noms anglais (`minecraft:cobblestone`, etc.).

## Contenu du dépôt

```
tortues/
  maj.lua         met à jour les programmes d'une tortue depuis GitHub
  manifeste.lua   liste des fichiers à installer, par rôle de tortue
  pionniere.lua   tortue pionnière : carrière, atelier de fours, sable, ordinateur central, usine à tortues
  central.lua     ordinateur central : écran de la base et registre des tortues
  radio.lua       liaison des tortues avec le central (état envoyé par rednet)
  fermiere.lua    tortue fermière : culture des perles d'Ender Tendril sous la base
  bucheronne.lua  tortue bûcheronne : ferme de chênes, bûches pour le charbon de bois
  LISEZMOI.md     kit de départ, installation, test et limites connues de la pionnière
tests/
  simulateur.lua  imitation de tortue CC:Tweaked pour tester hors du jeu
  test_atelier.lua  tests de l'atelier : lua tests/test_atelier.lua
  test_sable.lua  tests de la récolte de sable : lua tests/test_sable.lua
  test_central.lua  tests de l'ordinateur central : lua tests/test_central.lua
  test_radio.lua  tests de la liaison avec le central : lua tests/test_radio.lua
  test_limites.lua  limites du compilateur de CC:Tweaked (200 locales) : lua tests/test_limites.lua
  test_usine.lua  tests de l'usine à tortues : lua tests/test_usine.lua
  test_fermiere.lua  tests de la fermière : lua tests/test_fermiere.lua
  test_bucheronne.lua  tests de la bûcheronne : lua tests/test_bucheronne.lua
  test_base.lua  tests de `pionniere base` : lua tests/test_base.lua
  test_colonie.lua  tests du kit de la prochaine colonie : lua tests/test_colonie.lua
  test_jalons.lua  tests des jalons (grandes étapes datées) : lua tests/test_jalons.lua
outils/
  journaux.sh     lit les journaux et les jalons des tortues depuis le terminal du PC (Linux)
docs/
  ebauche.md      document préliminaire du projet
  installation.md procédure d'installation d'une nouvelle partie
```

## Installer et mettre à jour les programmes d'une tortue

**Première installation**, une seule commande dans la tortue :

```
wget run https://raw.githubusercontent.com/ftibo33/regne-des-robots/main/tortues/maj.lua pionniere
```

Elle installe `maj` puis tous les programmes du rôle `pionniere`, et retient ce rôle.

**Mise à jour** après une fusion : tape simplement

```
maj
```

`maj` lit la liste des fichiers dans [tortues/manifeste.lua](tortues/manifeste.lua), télécharge tout, et n'écrase les anciens fichiers que si tout est arrivé (sinon rien n'est modifié). Il ne touche jamais à `startup.lua` ni aux fichiers `etat_*` : un chantier en cours reprend normalement après la mise à jour. Si la tortue est en plein chantier, arrête-la d'abord (Ctrl+T), fais `maj`, puis `pionniere reprendre`.

Autres commandes :

- `maj <rôle>` : change le rôle de la tortue puis met à jour. `maj roles` liste les rôles.
- `maj <rôle> <branche>` : prend les fichiers d'une branche pour la tester avant de la fusionner, par exemple `maj pionniere claude/ma-branche`. Refais `maj` pour revenir à `main`.
- `maj disquette [rôle]` : avec un lecteur de disquette à côté, prépare une disquette d'installation. Une tortue neuve posée à côté du lecteur installe ses programmes toute seule au démarrage. C'est prévu pour l'usine à tortues (pas encore testé en jeu).

**Ajouter un programme** : ajoute une ligne dans `tortues/manifeste.lua`, dans `communs` (toutes les tortues) ou dans le rôle voulu. Les tortues le recevront au prochain `maj`.

Bon à savoir :

- **Le dépôt doit être public**, sinon GitHub refuse le téléchargement (erreur 404). En dépannage, le glisser-déposer décrit dans [tortues/LISEZMOI.md](tortues/LISEZMOI.md) marche toujours.
- `maj` demande d'abord à GitHub le numéro du dernier commit, ce qui évite le cache d'environ 5 minutes après une fusion. Si GitHub refuse (limite de 60 demandes par heure par adresse IP), il prend la branche telle quelle et le cache peut encore servir l'ancienne version quelques minutes.
- Si `maj` répond que le HTTP est désactivé, vérifie `http.enabled` dans `config/computercraft-server.toml` (le monde ou le serveur). Il est activé par défaut.

## Comment on travaille

Claude écrit le code et ouvre des pull requests ; Frank fait les revues, fusionne et teste en jeu. Le code Lua évite les accents dans les commentaires et les noms (l'écran des tortues les affiche mal).
