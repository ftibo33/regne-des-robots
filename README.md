# Le règne des robots

Des tortues [CC:Tweaked](https://tweaked.cc/) qui apprennent à se débrouiller seules dans Minecraft.

Au départ, une seule tortue pionnière avec quelques ressources. Elle construit les machines primitives (fours, etc.), un ordinateur central, une petite usine à tortues, puis une constellation GPS. Les tortues récoltent les ressources, fabriquent des tortues de relève, et à terme fondent de nouvelles colonies loin de la première base. Le but : voir jusqu'où des machines peuvent s'autogérer, se dupliquer et façonner leur monde, avec une instance du jeu ouverte 24/7.

L'ébauche complète du projet est dans [docs/ebauche.md](docs/ebauche.md).

## Où on en est

| Étape | État |
|---|---|
| 1. Tortue pionnière : carrière, tri, retour à la base, reprise après redémarrage | Brique 1 écrite, à tester en jeu |
| 2. Machines primitives (fours, transformation des ressources) | À faire |
| 3. Ordinateur central | À faire |
| 4. Usine à tortues | À faire |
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
  pionniere.lua   brique 1 de la tortue pionnière (carrière)
  LISEZMOI.md     installation, test et limites connues de la pionnière
docs/
  ebauche.md      document préliminaire du projet
```

## Télécharger un programme dans une tortue

CC:Tweaked sait télécharger un fichier depuis Internet avec `wget`. Dans la tortue, tape :

```
wget https://raw.githubusercontent.com/ftibo33/regne-des-robots/main/tortues/pionniere.lua pionniere.lua
```

Le dernier mot est le nom du fichier dans la tortue. Pour **mettre à jour** un programme, il faut d'abord effacer l'ancien, car `wget` refuse d'écraser un fichier existant :

```
rm pionniere.lua
wget https://raw.githubusercontent.com/ftibo33/regne-des-robots/main/tortues/pionniere.lua pionniere.lua
```

Bon à savoir :

- **Le dépôt doit être public.** Tant qu'il est privé, GitHub refuse le téléchargement (erreur 404) et il faut passer par le glisser-déposer décrit dans [tortues/LISEZMOI.md](tortues/LISEZMOI.md). Pour le rendre public : *Settings*, tout en bas *Change repository visibility*.
- GitHub garde les fichiers en cache environ 5 minutes : juste après une fusion, la tortue peut encore recevoir l'ancienne version.
- Pour tester une branche avant de la fusionner, remplace `main` par le nom de la branche dans l'adresse.
- Si `wget` répond que le HTTP est désactivé, vérifie `http.enabled` dans `config/computercraft-server.toml` (le monde ou le serveur). Il est activé par défaut.

## Comment on travaille

Claude écrit le code et ouvre des pull requests ; Frank fait les revues, fusionne et teste en jeu. Le code Lua évite les accents dans les commentaires et les noms (l'écran des tortues les affiche mal).
