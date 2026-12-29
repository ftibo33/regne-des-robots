# Procédure d'installation d'une nouvelle partie

Ce document décrit, dans l'ordre, comment démarrer une partie du *Règne des robots* : le jeu et ses mods, le monde, le choix du site, la base, le kit de départ de la pionnière et ses programmes. Le détail du fonctionnement de la pionnière est dans [tortues/LISEZMOI.md](../tortues/LISEZMOI.md).

Les noms d'objets sont donnés en anglais, comme dans le jeu.

## En bref : l'installation en 10 gestes

1. Profil CurseForge 1.21.1 + NeoForge + les mods de la section 1, dont `regne-recettes-1.2.0.jar` et ChickenChunks.
2. Nouveau monde **Default**, graine `Claude AI`, Paisible, commandes activées (section 2).
3. Tape les 3 commandes de règles : `/difficulty peaceful`, `/gamerule doTraderSpawning false`, `/gamerule keepInventory true`. **Laisse le cycle jour/nuit actif.**
4. Choisis le site : arbres, eau, sable, sol en terre, et un carré d'herbe plat (section 3). **Ne coupe pas les arbres**, la tortue s'en charge.
5. Note les coordonnées de la tortue et tape le `/spawnpoint` (section 4). Le Chunk Loader du kit remplace le `/forceload`.
6. Pose la tortue et ses trois coffres : le **coffre double** de dépôt, le coffre à cuire et le coffre carburant (section 5).
7. Mets **256 Coal** (4 piles) dans le coffre carburant, au-dessus de la tortue.
8. Mets **tout le reste du kit dans le coffre double** (section 6) : 7 sortes d'objets, rien dans la tortue.
9. Nomme la tortue (`label set pionniere`) et installe les programmes avec `wget` (section 7).
10. Tape **`pionniere base`** (section 8) et laisse faire : c'est la seule commande de production.

---

## 1. Installer le jeu et les mods (CurseForge)

Crée un profil CurseForge **Minecraft 1.21.1** avec le chargeur **NeoForge**, puis ajoute les mods suivants.

| Mod | Version testée | Rôle |
|---|---|---|
| NeoForge | 21.1.268 | Chargeur de mods |
| CC:Tweaked | 1.122.0 | Tortues et ordinateurs. **Pas sur CurseForge** pour 1.21.1 : à prendre sur Modrinth et à glisser dans le dossier `mods` du profil |
| Advanced Peripherals | 0.7.62b | Chunky Turtle (charge les chunks autour de la tortue), détecteurs |
| Mekanism | 10.7.20.86 | Machines des tortues (Metallurgic Infuser, Enrichment Chamber) ; les tortues gardent l'osmium, le cuivre et le reste utile |
| Mekanism Generators | 10.7.20.86 (**même version que Mekanism**) | Solar Generator (énergie de l'Enrichment Chamber, puis du Metallurgic Infuser) |
| Generator Galore | 1.21.1-1.3.4 NeoForge | Copper Generator : premier courant du Metallurgic Infuser, au charbon, sans lave |
| Ex Deorum | dernière NeoForge 1.21.1 | Porcelain Crucible : fait de la lave avec de la Cobblestone et une Torch, donc l'Obsidian des Ender Chests |
| regne-recettes (notre mini-mod) | [regne-recettes-1.2.0.jar](../mods/regne-recettes-1.2.0.jar) (bouton *Download raw file*, à glisser dans le dossier `mods`) | 8 Dirt autour d'un Water Bucket = 8 Clay Ball (le Bucket est rendu), et les Shears deviennent un outil de tortue : la bûcheronne cueille des feuilles pour le Bone Meal. **Retire les anciennes versions** (1.0.0, 1.1.0) |
| ChickenChunks (+ CodeChicken Lib) | 2.12.0.103 NeoForge 1.21.1 (Modrinth) | Chunk Loader : la base reste chargée sans toi, et ses plantes poussent. Recette sans cuir par regne-recettes |
| Functional Storage | **1.5.8** (CurseForge ; la 1.5.7 peut figer le monde à l'ouverture) | Storage Controller et Drawers, que la base fabrique elle-même (section « Stockage ») |
| Titanium | 4.0.57 | Bibliothèque exigée par Functional Storage |
| Trash Cans (SuperMartijn642) | dernière 1.21.1 | Item Trash Can sous la tortue à la base (elle la fabrique) |
| Ender Tendril | dernière NeoForge 1.21.1 (Modrinth) | Perles de l'Ender sans mobs (modem sans fil) |
| Ender Storage (+ CodeChicken Lib) | 2.13 NeoForge 1.21.1 (Modrinth) | Coffres Ender de couleur : deux coffres de même couleur partagent leur contenu. La mineuse nomade en porte un et n'a plus à rentrer à la base. Demande **CodeChicken Lib** |
| Enriching Blaze Powder | dernière 1.21.1 | Bloc de redstone cuit = poudre de blaze (yeux de l'Ender sans Nether) |
| Sky's Overworld Quartz | 1.2 NeoForge 1.21.1 (Modrinth) | Minerai de quartz dans l'Overworld (fragments, 4 = 1 quartz) pour le Geo Scanner. **À installer avant de créer le monde** : le minerai n'apparaît que dans les chunks générés après son installation |
| JEI (Just Enough Items) | dernière 1.21.1 | Recettes, aide pour toi seulement |
| spark | 1.10.97 (**version 1.21.1**, pas 1.21.11 qui fait planter) | Profilage du lag |
| Chunky | 1.4.23 | Prégénération du monde (facultatif) |

Le jeu tourne **en anglais** : les programmes reconnaissent les objets par leur identifiant (`minecraft:sand`, etc.), donc la langue n'a pas d'effet sur eux, mais ce document utilise les noms anglais.

Vérifie que le HTTP de CC:Tweaked est activé (il l'est par défaut) : `http.enabled = true` dans `config/computercraft-server.toml` du monde.

## 2. Créer le monde

1. **Nouveau monde**, type **Default** (pas superflat : la roche-mère y est à 4 blocs et la carrière s'arrête tout de suite).
2. Mode de jeu au choix (créatif pour tester, survie pour la vraie partie), **commandes activées**.
3. **Difficulté : Paisible** (Peaceful). Décidé : pas de mobs.
4. Graine du monde (à noter pour pouvoir recréer le même monde) :

   **Graine : `Claude AI`** (graine texte, à taper telle quelle, avec la majuscule et l'espace)

5. Une fois dans le monde, tape ces commandes :

```
/difficulty peaceful
/gamerule doTraderSpawning false
/gamerule keepInventory true
```

- `doTraderSpawning false` : le marchand ambulant et ses lamas apparaissent même en Paisible ; ils gêneraient les tortues.
- `keepInventory true` : si tu meurs (chute, lave, noyade), tu gardes ton inventaire.
- **Ne coupe pas le cycle jour/nuit** (`doDaylightCycle` doit rester à `true`, c'est la valeur par défaut) : l'horloge de jeu s'arrête sinon, et la minuterie de la fermière (liane au sol depuis 2 h, en temps de jeu) n'avance plus : elle ne récolterait jamais.

6. *(Facultatif)* Prégénère le monde autour de la future base avec Chunky, pour éviter le lag quand les tortues s'éloignent : `/chunky center <x> <z>`, `/chunky radius 1000`, `/chunky start`.

## 3. Choisir le site de la base

Cherche une **plaine boisée près d'une rivière**. Le kit ne contient plus ni bois, ni terre, ni sable : la tortue les récolte sur place pendant sa première étape.

| Il faut | Où | Pourquoi |
|---|---|---|
| **5 arbres au moins** (plus, c'est mieux), des **chênes** de préférence | à moins de 24 blocs | 24 bûches et 12 Oak Sapling. Il faut des chênes, puisque la bûcheronne plante des Oak Sapling. Évite les Dark Oak (tronc de 2 x 2) |
| **Sol en terre** (herbe) | presque tout le site, dans les 24 blocs | 32 Dirt : le sol des arbres de la bûcheronne et l'argile du Porcelain Crucible |
| **Eau** (rivière, lac) | à moins de 20 blocs | Rive des Sugar Cane (le pied doit toucher l'eau), et l'eau du Bucket |
| **Sable** (plage) | à moins de 24 blocs | Verre des ordinateurs |
| **Carré d'herbe plat de 3 x 3** (grass_block, rien dessus) | à 8 à 20 blocs de la tortue, au plus 1 bloc plus haut et 8 plus bas | Enclos du mouton, pour la laine des Ender Chests |

Conseils :

- **Oriente la tortue pour que la rivière ne soit ni devant elle ni à sa droite, tout près** : son puits part juste devant.
- Le sol sous la base doit être plat sur environ 8 blocs de large (fours à gauche, coffre à cuire à droite).
- Ne construis rien **à moins de 24 blocs** de la base : la tortue s'y déplace en surface, et elle creuse ce qui la gêne sur la couche juste au-dessus des coffres.

### Le terrain avant `pionniere base`

**Ne dégage pas les arbres du site** : ce sont ses premières bûches. Il suffit que la base elle-même soit plate et libre. Les mesures sont en blocs, vues depuis la tortue :

| Zone | Gauche | Droite | Derrière | Devant | À prévoir |
|---|---|---|---|---|---|
| **Base** (coffres, fours, machines, central, berceau) | 9 | 2 | 5 | 5 | plat, ni arbre, ni eau |
| **Ferme des perles** (x 0 à 2, z -5 à -12) | | 3 | de 5 à 13 | | **ni eau ni construction** ; les arbres peuvent rester |
| **Solar Generators** (x = -6, z = 0 et z = 4) | 6 | | | 4 | **ciel libre** au-dessus : ils ne produisent rien à l'ombre |
| **Bois de la bûcheronne** (12 chênes) | | de 6 à 22 | de 8 à 20 | | ni eau, ni construction ; elle dégage elle-même le naturel |

La **ferme des perles** est montée en surface par la fermière : les lianes pendent sous des cobblestones en l'air (17 blocs de haut), et l'eau qui coule les emporterait. Pas de source d'eau infinie à faire : l'eau du site suffit.

## 4. Noter la base

Une fois l'emplacement de la tortue choisi, appuie sur **F3** et note :

- les **coordonnées** de la case de la tortue : `X = ______  Y = ______  Z = ______`
  (monde de test « Claude AI » : base vers **X = -2254, Y = 65, Z = 3331**, biome *sparse_jungle*, près d'une rivière et d'une plage ; à préciser une fois la tortue posée)
- la **direction** vers laquelle elle regarde (la carrière) : `______` (North, South, East ou West)

**Chunks de la base :** avec le **Chunk Loader** dans le kit, rien à taper, la pionnière le pose au premier passage en (6, -1, -7). Sans lui seulement, charge les chunks à la main : Tout ce que les tortues utilisent autour de la base (sable à 24 blocs, ferme des perles, bûcheronne à 22 blocs) tient dans un carré de ±24 blocs, quelle que soit l'orientation de la tortue. Avec `X` et `Z` les coordonnées de la tortue notées plus haut :

```
/forceload add <X-24> <Z-24> <X+24> <Z+24>
```

(exemple, base en -2254 3331 : `/forceload add -2278 3307 -2230 3355`, soit au plus 16 chunks). `/forceload query` liste ce qui est chargé, et `/forceload remove all` annule. Ces chunks restent chargés même sans joueur, et c'est ce qui permet à la fermière, à la bûcheronne et à la base de travailler quand tu es loin. Les autres tortues n'ont donc pas besoin de Chunky Turtle : seule la pionnière en porte une, pour ses galeries loin de la base (le `/forceload` ne couvre pas ses tunnels).

Puis place ton point de réapparition près de la base, pour ne pas te retrouver loin des tortues :

```
/spawnpoint @s <x> <y> <z>
```

(ou dors dans un lit posé à côté de la base). Pour revenir à la base de n'importe où : `/tp @s <x> <y+1> <z>`.

## 5. Disposition de la base

La tortue est au centre. Coordonnées relatives à la tortue : x vers sa droite, y vers le haut, z devant elle.

**En coupe (de côté) :**

```
                 [coffre carburant]          y = +1 : 256 Coal
[coffre double  ][    TORTUE     ] -> -> ->  y =  0 : le puits est juste devant elle
                 [ (Trash Can)   ]           y = -1 : elle la pose elle-même
```

**Vue de dessus, sur la couche de la tortue (y = 0)** :

```
                       ^ puits et galeries (devant) ^

 x = -5  -4  -3  -2  -1      0            +1
    (F) (F) (F) (F)  ( )  [TORTUE]  [coffre a cuire]     z =  0
                          [== coffre double de depot ==] z = -1
                          (ordinateur central)           z = -2
                          (lecteur de disquette)         z = -3
                          (berceau : tortues neuves)     z = -4
```

Entre crochets : ce que **tu** poses. Entre parenthèses : ce qu'elle pose.

| Élément | Position | Qui le pose |
|---|---|---|
| **Coffre double** de dépôt | derrière la tortue : (0, 0, -1) et (+1, 0, -1), donc une moitié juste derrière elle et l'autre **vers sa droite** | toi |
| **Coffre carburant** | au-dessus de la tortue (0, +1, 0) | toi, avec 256 Coal |
| **Coffre à cuire** (simple) | à droite de la tortue (+1, 0, 0) | toi (c'est lui qui active l'atelier). Pose-le en restant accroupi (**Shift**), pour qu'il ne se colle pas à un autre coffre |
| Item Trash Can | sous la tortue (0, -1, 0) | la tortue |
| 4 fours | à gauche, x = -2 à -5 | la tortue |
| Passage | à gauche, x = -1 | **laisser vide** |
| Ordinateur central, lecteur, berceau | (0, 0, -2), (0, 0, -3), (0, 0, -4) | la tortue |
| Copper Generator, Metallurgic Infuser | (-8, -1, 0), (-7, -1, 0) | la tortue |
| Storage Controller et Drawers | à la place du coffre double, et x = -2 à -7, z = -1 | la tortue, plus tard (voir « Stockage ») |

Laisse **libres** : les 6 cases à gauche de la tortue, la couche juste au-dessus des fours (elle y passe pour remplir les fours) et la couche juste en dessous (elle y creuse un tunnel pour vider les fours), ainsi que les cases derrière le coffre de dépôt, la colonne à droite derrière la base (x = +1, z = -1 à -5, le chemin de la fermière) et la place de sa ferme (x = 0 à +2, z = -6 à -12).

Tu peux poser la tortue **dans n'importe quel sens** une fois les coffres en place : à la base, elle fait un tour sur elle-même et retrouve son orientation grâce aux coffres.

## 6. Kit de départ de la pionnière

**La tortue :** une **Mining Turtle** (tortue + pioche en diamant). Le Chunk Controller va dans le coffre avec le reste : elle le monte elle-même. Une *Chunky Mining Turtle* déjà montée marche aussi.

**Dans le coffre carburant, au-dessus :** **256 Coal** (4 piles). Elle s'y sert toute seule, même avec un réservoir vide, et ses fours aussi. Le bois de la bûcheronne prend ensuite le relais.

**Dans le coffre double, derrière :**

| Objet | Quantité | Pourquoi |
|---|---|---|
| Crafting Table | 1 | Elle l'équipe pour tout fabriquer |
| Ender Pearl | 16 | Impossibles à trouver en Paisible : Wireless Modems, yeux de l'Ender du GPS, Ender Chests |
| Ender Tendril Seed | 4 | Culture de perles de la fermière, qui prend le relais du kit |
| Chunk Controller (Advanced Peripherals) | 1 | Garde son chunk chargé loin de la base |
| Sugar Cane | 12 | 6 deviennent du papier (Floppy Disk du central, puis Linking Tool), 6 sont plantées sur la rive |
| Sheep Spawn Egg | 1 | Le mouton de l'enclos : la laine des 2 Ender Chests |
| Chunk Loader (ChickenChunks) | 1 | Remplace le `/forceload`. La base en fabriquera pour les colonies : 2 Diamond, 1 Ender Pearl, 5 Gold Ingot, 1 Obsidian |

C'est tout. Ce qui était au kit avant est maintenant fait ou récolté sur place : bûches, Oak Sapling, Dirt, sable, redstone, Bucket, Item Trash Can, Floppy Disk, Wireless Modem, Ender Chests, Storage Controller, Drawers et Linking Tool. Il n'y a plus de lave à verser ni de Basic Fluid Tank à remplir.

### Tout obtenir avec /give

```
/give @s computercraft:turtle_normal 1
/give @s minecraft:diamond_pickaxe 1
/give @s minecraft:chest 4
/give @s minecraft:coal 256
/give @s minecraft:crafting_table 2
/give @s minecraft:ender_pearl 16
/give @s endertendril:ender_tendril_seed 4
/give @s advancedperipherals:chunk_controller 1
/give @s minecraft:sugar_cane 12
/give @s minecraft:sheep_spawn_egg 1
/give @s chickenchunks:chunk_loader 1
/give @s minecraft:white_bed 1
```

Pose une des deux Crafting Table et mets-y la tortue et la pioche côte à côte : tu obtiens la Mining Turtle. L'autre Crafting Table va dans le coffre double. Les 4 coffres sont le coffre double (2), le coffre carburant et le coffre à cuire. Le lit sert de point de réapparition.

Si une commande répond « Unknown item », tape le début de l'identifiant (par exemple `/give @s endertendril:`) puis **Tab** : le jeu propose les noms exacts.

### Bûcheronne : charbon de bois en boucle fermée

La première tortue fabriquée cultive 12 chênes **derrière la base** et rapporte des bûches au dépôt ; la pionnière les cuit en charbon de bois. Elle coûte 7 lingots de fer, 3 diamants, 1 redstone et 3 bûches, et reçoit à sa naissance les Oak Sapling et jusqu'à 16 Dirt récoltés sur le site. Elle dégage elle-même le terrain naturel de son bois (x = 8 à 22, z = -8 à -20). Détails dans `tortues/LISEZMOI.md`, section 11.

## 7. Installer les programmes

### Préparation de la tortue

1. Pose la tortue à sa place, ouvre-la (clic droit).
2. Donne-lui un nom, pour qu'elle garde ses fichiers et son carburant si on la casse :
   ```
   label set pionniere
   ```

Pas besoin de lui donner du charbon ni de taper `refuel all` : avant de partir de la base, elle fait le plein elle-même dans le coffre du haut, même avec un réservoir vide.

### Téléchargement

Une seule commande installe `maj` et les programmes de la pionnière :

```
wget run https://raw.githubusercontent.com/ftibo33/regne-des-robots/main/tortues/maj.lua pionniere
```

Ensuite, après chaque fusion d'une PR, tape juste :

```
maj
```

**Sur une tortue déjà en service avant le 25 déc.** (partie du labo), si `maj` s'arrête sur « Out of space », tape-la une seconde fois : la première a installé le `maj.lua` qui sait faire de la place.

`maj` ne touche jamais à `startup.lua` ni aux fichiers d'état : un chantier en cours reprend normalement. Pour tester une branche avant la fusion : `maj pionniere <nom-de-la-branche>`.

### En dépannage : glisser-déposer

Si la tortue n'a pas accès à Internet (HTTP désactivé), télécharge `tortues/pionniere.lua` et `tortues/maj.lua` depuis GitHub (bouton *Download raw file*), ouvre la tortue dans Minecraft et fais glisser les fichiers depuis l'explorateur Windows sur sa fenêtre. CC:Tweaked les copie tout seul. Tape `ls` pour vérifier.

## 8. Lancer la pionnière

Toutes les commandes se tapent dans la tortue.

| Commande | Ce qu'elle fait |
|---|---|
| **`pionniere base`** | **LA commande à taper après l'installation.** Elle enchaîne tout, dans l'ordre décrit plus bas, puis mine sans fin. Reprise automatique après un redémarrage, étape par étape ; ce qui manque est attendu ou cherché |
| `pionniere colonie` | Comme `pionniere base`, sur un terrain en terre à peu près plat, sans arbres, eau ni sable : voir « Colonie » plus bas |
| `pionniere <largeur> <longueur> <profondeur>` | Nouveau chantier de carrière : `<largeur>` vers la droite, `<longueur>` devant, `<profondeur>` vers le bas (sa couche comprise). Exemple de test : `pionniere 5 5 9` |
| `pionniere galeries [tunnel [branche [niveau]]]` | **Minage de production** : un puits devant la base jusqu'à la roche-mère, puis un tunnel principal (`tunnel` blocs, 60 par défaut) et des branches de `branche` blocs de chaque côté tous les 3 blocs (24 par défaut), au niveau « fond du puits + 5 » (au-dessus de la roche-mère mêlée). `niveau` (y relatif à la base, -3 ou moins) remplace ce choix. Elle ne remonte que si l'inventaire est plein ou le carburant bas, puis reprend où elle en était. Exemple de test : `pionniere galeries 12 6 -20` |
| `pionniere reprendre` | Reprend le chantier en cours (automatique au redémarrage grâce à `startup.lua`) |
| `pionniere annuler` | Oublie le chantier en cours (elle ne rentre pas : ramène-la à la base si elle est ailleurs) |
| `pionniere atelier` | Sans carrière : fabrique et pose les 4 fours, puis cuit (verre, charbon de bois, lingots) jusqu'à ce que tout soit cuit |
| `pionniere sable` | Récolte du sable autour de la base jusqu'à 256, tout de suite |
| `pionniere sable oublier` | Pareil, mais revisite aussi les colonnes déjà notées sans sable |
| `pionniere central` | Fabrique et pose l'ordinateur central, son lecteur et son modem |
| `pionniere gps` | Fabrique et pose les 4 hôtes GPS (voir « Constellation GPS » plus bas). Automatique dans `pionniere base` ; la commande sert à la relancer à la main |
| `pionniere tortue` | Fabrique une Mining Turtle (rôle `fermiere`) et la pose derrière le lecteur ; il faut 7 lingots de fer et 3 diamants au dépôt |
| `pionniere tortue bucheronne` | Pareil avec le rôle `bucheronne` (ferme de chênes derrière la base, charbon de bois) ; met 8 à 16 pousses de chêne au dépôt avant |
| `pionniere cuivre`, `pionniere enclos`, `pionniere creuset` | Essais au labo d'une seule étape : Copper Generator, enclos du mouton, Porcelain Crucible (voir `tortues/LISEZMOI.md`) |
| `pionniere atelier veille` | Reste à la base et repasse toutes les 10 min : cuit les bûches de la bûcheronne, récolte du sable si besoin |
| `maj` | Met les programmes à jour depuis GitHub |
| `maj disquette` | Prépare une disquette d'installation pour une tortue neuve (lecteur de disquette à côté) |

**Ctrl+T** maintenu arrête un programme. Au redémarrage, la tortue attend 3 secondes avant de reprendre son chantier : **Ctrl+T** pendant ce temps annule la reprise.

### Démarrage automatique : `pionniere base`

Une fois le kit, les coffres et les programmes en place (sections 5 à 7), **tape `pionniere base`** et laisse faire. Rien d'autre à lancer : ni `central`, ni `tortue`, ni `galeries`. Garde le cycle jour/nuit actif (voir section 2) et passe le monde en 24/7 quand tu veux : un redémarrage reprend à la bonne étape.

**L'ordre des étapes :**

| Étape | Ce qu'elle fait |
|---|---|
| 1. Surface | bûches, Oak Sapling et Dirt des arbres du site, sable, 6 Sugar Cane plantées, 4 fours (elle mine un peu de Cobblestone devant la base), Item Trash Can |
| 2. Première descente | puits et galeries : fer, cuivre, redstone, diamants |
| 3. Cerveau et bois | Floppy Disk, ordinateur central et son Wireless Modem, Bucket, bûcheronne, fermière |
| 4. Énergie | Copper Generator et Metallurgic Infuser, Enrichment Chamber et son Solar Generator, puis un Solar Generator pour l'Infuser |
| 5. Autonomie | Storage Controller et Drawers, GPS, Geo Scanner, mouton et Porcelain Crucible, 2 Ender Chests, mineuse nomade |
| 6. Kit de colonie | Bucket, Storage Controller, Solar Generators, Linking Tool de rechange |

Une étape qui n'aboutit pas ne bloque pas la partie : après 12 passages à la base, elle commence la suivante et réessaie la première à chaque passage. Le fichier `jalons` (choix 5 de `outils/journaux.sh`) date chaque grande étape.

**Vérification du kit (premier départ seulement).** Au premier `pionniere base`, elle contrôle son kit et l'écrit à l'écran :

- **INDISPENSABLE** (elle attend, tu complètes, elle revérifie toutes les 10 secondes) : coffre de dépôt derrière elle, coffre carburant au-dessus, au moins 64 Coal, 1 Crafting Table, 1 Ender Pearl, 3 Sugar Cane (le papier du Floppy Disk).
- **Facultatif** (simple avertissement, elle continue) : moins de 256 Coal, 16 Ender Pearl, 12 Sugar Cane ou 4 Ender Tendril Seed ; pas de Chunk Controller ; pas de Sheep Spawn Egg.

Si tu quittes pendant l'attente, `pionniere reprendre` refait la vérification. `pionniere base tant-pis` continue malgré les manques. Aucune vérification sur une base déjà avancée.

**Coffre double plein ?** Avant les Drawers, si le dépôt déborde, elle jette le surplus des objets dont elle a déjà 4 piles, plutôt que d'attendre sans fin.

**Redstone** : une fois les 128 Blaze Powder au dépôt, elle en garde 512 (une case de Drawer 2x2) et jette le surplus. La pionnière et la mineuse laissent alors son minerai, jusqu'à ce que le stock passe sous 384. Avant les 128 poudres, toute la redstone est gardée pour les faire.

### Colonie : s'installer n'importe où (`pionniere colonie`)

Pour un site choisi et aplani par l'éclaireuse, ou n'importe quel terrain en terre à peu près plat. La tortue pose elle-même ses 4 Chests, plante ses arbres, creuse son bassin d'eau infinie, plante ses Sugar Cane autour et fait son sable au Crusher. Ensuite, c'est le même programme que `pionniere base`. **Essayé au simulateur seulement.**

1. Prends une Mining Turtle neuve avec un **Chunk Controller** équipé à côté de la pioche (comme l'éclaireuse).
2. Pose-la à la position donnée par `eclaireuse bilan` (X, Y et Z comptés depuis le départ de l'éclaireuse), tournée vers la **face** indiquée. La base s'étend derrière elle.
3. `label set colonie` (un autre nom que la première pionnière, pour les distinguer dans les journaux et au central), puis le `wget` de la section 7, sans rien y changer : le rôle reste `pionniere`.
4. Mets le kit **dans la tortue** : il remplit exactement ses 16 cases.

| Objet | Quantité | Sert à |
|---|---|---|
| Chest | 4 | dépôt double, coffre à cuire, coffre carburant |
| Coal | 256 | 4 piles |
| Crafting Table | 1 | fabriquer |
| Ender Pearl | 16 | modems, GPS |
| Ender Tendril Seed | 4 | ferme à perles |
| Sugar Cane | 12 (1 au moins) | papier |
| Chunk Loader | 1 | garder la base chargée |
| Water Bucket | 2 | 2 cases, bassin d'eau infinie |
| Oak Sapling | 64 (4 au moins) | arbres |
| Crusher | 1 | Cobblestone, puis Gravel, puis Sand |
| Solar Generator | 3 (1 au moins) | le premier alimente le Crusher |
| Basic Universal Cable | 3 (1 au moins) | un sous chaque Solar Generator |

5. Tape **`pionniere colonie`**. S'il manque un objet indispensable, elle le dit et attend.

Le premier arbre demande une quinzaine de minutes ou plus, et le Crusher s'arrête la nuit : le départ est plus lent que sur un site avec arbres et plage.

### Ordre à la main (pour tester une brique)

1. `pionniere 5 5 9` : une petite carrière. Elle pose la poubelle, creuse, et ramène de la cobblestone et les premiers minerais. À son retour, comme le coffre à cuire est là, elle équipe l'établi, fabrique et pose les 4 fours, puis part chercher du sable si le stock baisse.
2. `pionniere atelier` : finit la cuisson sans creuser (repasse toutes les 30 s jusqu'à ce que tout soit cuit). Pour tester l'atelier sans carrière, donne-lui 32 cobblestone.
3. Agrandis ensuite la carrière (par exemple `pionniere 16 16 40`).

## 9. Avant le 24/7

- **Chunky Turtle** sur la pionnière (déjà dans le kit, section 6) et `/forceload` de la base (section 4) : sans eux, les tortues s'arrêtent quand leur chunk se décharge et reprennent quand tu reviens.
- **Cycle jour/nuit actif** (`doDaylightCycle true`) : la minuterie de la fermière en dépend.
- Choisir la machine qui fera tourner le serveur 24/7 (pas encore décidé).
- Garde ce document à jour : graine, coordonnées de la base et liste des mods.

## Constellation GPS

Dans `pionniere base`, une fois le central et son modem Ender posés, la pionnière fabrique et pose **4 ordinateurs hôtes GPS** en l'air au-dessus de la base, un par passage à la base, chacun avec un **modem Ender** (portée illimitée). Une tortue avec un modem peut alors se situer (`gps.locate`, ou `radio.localiser()` dans le code des tortues).

- **Rien à saisir.** Les coordonnées sont celles de la **base** (x vers la droite, y vers le haut, z devant, base en 0, 0, 0), les mêmes que les tortues comptent déjà ; elles suivent la base si tu la déplaces. Ce ne sont pas les coordonnées Minecraft (CC:Tweaked ne peut pas les connaître) mais les distances y sont exactes.
- **Position des modems** (repère de la base) : (-5, 4, -6), (5, 4, -6), (0, 4, 5) et (0, 10, -1) ; chaque ordinateur est un bloc plus loin vers la droite. Les 4 ne sont pas dans un même plan, condition du GPS. Tout est dans le rayon du `/forceload` de la base.
- **Coût** : 4 modems Ender = **32 lingots d'or** et 4 yeux de l'Ender (perle + poudre de blaze), plus 4 ordinateurs (28 stone, 4 redstone, 4 vitres). L'or va **d'abord au modem Ender du central** (8), puis aux hôtes.
- **Ne bloque jamais le reste** : sans or, sans œil ou sans stone, elle le note au journal (`pionniere journal 30`) et réessaie au passage suivant. `K.GPS = false` en tête de la section GPS de `pionniere.lua` désactive tout.
- **Pour tester sans attendre l'or** : `/give @s minecraft:gold_ingot 40` dans le coffre de dépôt (derrière la tortue), puis `pionniere gps`.
- **Vérification** : à la fin, si la pionnière a un modem, elle se localise à la base et écrit au journal `GPS verifié : la base se lit en (0, 0, 0)`. Autrement, depuis une tortue avec modem : `lua` puis `print(gps.locate(2))`.
- **Chaque hôte** est programmé dans le berceau (à côté du lecteur) : un `startup.lua` lance `gps host x y z` quand un modem sans fil est présent, et l'ordinateur s'appelle `gps-1` à `gps-4`. Il redémarre seul avec le monde.


## Mineuse nomade (coffre Ender Storage)

La base fabrique elle-même les 2 Ender Chests, avec la laine de l'enclos et l'Obsidian du Porcelain Crucible (voir `tortues/LISEZMOI.md`). La mineuse naît ensuite.

Au lieu de rentrer à la base quand son inventaire est plein ou son carburant bas, la pionnière peut porter un coffre Ender (mod Ender Storage) : elle le pose sur place (au-dessus d'elle), y vide son stock, y prend du charbon qu'elle brûle, puis le casse et le reprend. Un coffre de même couleur à la base partage son contenu : celui qui tient la base le vide dans le dépôt et y met du charbon.

- **Activer** : arrête-la (Ctrl+T) quand elle mine en galeries, puis tape `pionniere nomade`. Elle doit porter un coffre Ender (le 2e est au dépôt : pose-le à côté du dépôt avec un coffre quelconque à vider). `pionniere nomade arret` annule, seulement tant qu'elle est au premier hub.
- **Charbon** : il doit être en tête du coffre jumeau. Vide-le entièrement, puis remets-y du charbon d'abord. Sans charbon, elle attend sur place et le central affiche « coffre:attente ».
- **Sans fin** : quand les quatre bras d'un tronc (hub) sont finis, elle creuse jusqu'au hub voisin (grille en spirale, espacement 2 x (bras + branche) + 3) et recommence. Elle reste sur le réseau (niveau) où elle se trouve quand tu l'actives.
- **Vérifié par lecture du code, pas encore en jeu** : l'identifiant `enderstorage:ender_chest`, l'accès des tortues au coffre, et le fait qu'un coffre cassé se rend avec sa couleur.

### La relève : la mineuse nomade est fabriquée par l'usine

Après la bûcheronne et la fermière, l'usine fabrique une 3e tortue, la **mineuse** (même coût : 7 fer, 3 diamants). Dès qu'elle est née, la pionnière **ne mine plus** : elle devient la gardienne de la base (fours, sable, central, usine) et sert le coffre jumeau.

- **Dotation de la mineuse** : 1 coffre Ender, le **contrôleur de chunks de la pionnière** (elle le retire de son côté et le lui cède, pour que la mineuse reste chargée loin de la base : la pionnière garde son modem), 16 charbons et un modem sans fil si possible. La pionnière garde le 2e coffre Ender : c'est le jumeau.
- **Démarrage de la mineuse** : la disquette du central ne peut pas porter `pionniere.lua` (trop gros) : un petit programme `mineuse.lua` le télécharge avec `maj mineuse` au premier démarrage (il faut Internet dans le jeu), puis lance `pionniere mineuse`. Elle s'oriente avec le lecteur de disquette voisin et creuse à l'opposé de la base : son puits est à 5 blocs de celui de la pionnière, mais son niveau est 4 blocs plus haut (fond + 9, au lieu de fond + 5), pour que les galeries ne se recoupent pas.
- **Coffre jumeau** : la gardienne le pose en (0, 0, -5), derrière le berceau, et le sert par le couloir du dessus toutes les 5 minutes : elle le vide (le stock va au dépôt, le minerai aux fours, le charbon au coffre carburant) puis y remet jusqu'à 128 charbons EN TÊTE, sans entamer les 32 réservés aux fours. Sans charbon, la mineuse attend sur place et le central affiche `coffre:attente`.
- **Sur ta partie en cours** : `maj` sur la pionnière suffit. Les coffres Ender doivent être dans son inventaire (2). Elle fabriquera la mineuse quand le dépôt aura le fer et les diamants.
- **Contrôleur de chunks de la mineuse** : la pionnière lui cède le sien à sa naissance (ou en prend un au dépôt) et l'écrit au journal s'il n'y en a pas. Sans contrôleur, la mineuse s'arrête loin de la base dès que son chunk est déchargé. Si elle n'en a pas, elle le **demande** à chaque échange (une *cobbled deepslate* déposée dans le coffre Ender, et un signal au central) ; la gardienne, qui lit le coffre toutes les 5 minutes, lui en envoie un par le coffre jumeau : le sien, un du dépôt, sinon elle **le fabrique** (4 lingots de fer, 4 redstone, 1 œil de l'Ender ; disposition à confirmer en jeu, deux sont essayées). La demande est retenue jusqu'à ce que la mineuse ait pris le contrôleur (un seul est fabriqué par demande) et la mineuse l'équipe à son échange suivant. `pionniere controleur` (Ctrl+T sur la gardienne, puis `pionniere reprendre`) force l'envoi. Chaque redémarrage de la mineuse écrit au journal ce qu'elle porte et sa position dans le repère de la base.
- **Changement de niveau (fer en haut, diamants au fond)** : la mineuse ne voit pas le dépôt, c'est la gardienne qui décide. À chaque service, elle applique la règle habituelle (fer sous 32 : haut, jusqu'à 64) et, si la mineuse doit changer de niveau, glisse des cobblestones dans le coffre jumeau : **une** = niveau haut (fer), **deux** = niveau de l'or (fond + 41, tant que le GPS manque d'or). **Trois de plus** (3, 4 ou 5) = même niveau, mais assez de redstone au dépôt : laisse son minerai. À la fin de chaque tronc, la mineuse fait un échange, lit le coffre et, si le voeu a changé (et après au moins 150 étapes sur son niveau), creuse un puits jusqu'à l'autre niveau (fond + 81 pour le haut, fond + 41 pour l'or) et y commence un hub, ou reprend celui qu'elle y avait laissé. Chaque niveau garde sa progression. Elle ne dépose jamais de cobblestone elle-même (elle en garde 64 et jette le reste), donc le signal est sans ambiguïté.

### Sugar Cane : papier et Linking Tool de rechange

La pionnière cultive elle-même la Sugar Cane, **au bord de l'eau naturelle** : ni seau, ni bassin, ni terre à fournir. Elle plante 6 des 12 cannes du kit dès la première étape, et coupe plus tard.

- **Trouver la rive** : elle vole à y = 5 (au-dessus des Drawers et des hôtes GPS), sonde le sol toutes les 6 cases, au plus à 24 blocs de la base, hors de la base et de la plantation de la bûcheronne. Budget total : 3000 de carburant, une seule fois.
- **Planter** : 6 pieds au nouveau départ (3 sinon), avec la canne du dépôt ; s'il n'y en a pas, elle cherche une canne sauvage sur la rive et la replante.
- **Couper** : toutes les 2 heures au plus tôt (le délai double si rien n'a poussé), en laissant toujours le pied, et seulement s'il manque des cannes.
- **Fabriquer** : 5 papier, 2 lingots d'or, 1 diamant et 1 Drawer donnent un **Linking Tool de rechange**, laissé au dépôt pour la première colonie. Elle laisse 8 lingots d'or et 4 diamants au dépôt.
- **S'arrêter** : avec le Linking Tool de rechange et 4 cannes au dépôt, plus aucune sortie. Elle ne sort pas non plus s'il y a moins de 64 charbons au coffre du haut. `pionniere cannes` passe outre si elle a déjà 1500 de carburant, et affiche toujours un **bilan** : ce qu'elle a fait, ou pourquoi elle ne sort pas.

Commandes : `pionniere journal` (lignes « Sugar Cane »), et `pionniere cannes` pour une sortie tout de suite (sur la gardienne au repos : Ctrl+T, `pionniere cannes`, puis `pionniere reprendre` ; son chantier est gardé). À vérifier en jeu : la plantation avec `placeDown`, la pousse loin d'un joueur, et si le Controller accepte le Linking Tool déposé par la tortue (sinon elle le garde sur elle).

### Le Geo Scanner : miner sans deviner

Après le GPS (et donc avant la mineuse), la pionnière fabrique un **Geo Scanner** (Advanced Peripherals) dès que le dépôt a de quoi : 4 diamants, 10 lingots de fer, 8 stone, 6 cobblestone, 1 quartz et 30 redstone (en plus des 16 de réserve ; la poudre de blaze laisse ces 30 redstone tant que le scanner n'est pas fait). Elle le pose en première case du coffre jumeau, et la mineuse le prend à son prochain échange : **rien à faire à la main**, et elle continue de miner comme avant tant qu'elle ne l'a pas.

- **Avec le scanner**, elle ne creuse plus de branches : seulement le tronc. Tous les 8 blocs de tronc, elle scanne un cube de 17 blocs (gratuit, aucun carburant), puis, en passant devant un minerai, fait un détour droit jusqu'à lui (de côté, puis en hauteur, jusqu'à 14 cases au plus), suit son filon et revient par le même chemin. Pas de détour s'il y a de l'eau, de la lave ou de la roche-mère sur le trajet, ni si le carburant ne suffit pas pour revenir.
- **Orientation** : le scanner donne des positions dans les axes du monde, pas ceux de la tortue. Au premier scan, elle pose une cobblestone devant elle, la repère au scan et la reprend (journal : « Scanner calibré : mon avant regarde vers le nord »).
- **Côté** : le scanner prend la place du contrôleur de chunks (ou du modem) le temps du scan, puis tout est remis.
- **À vérifier en jeu après `maj`** : « Geo Scanner pret » au journal de la pionnière, « Geo Scanner recu par le coffre Ender » au journal de la mineuse (`pionniere journal`), puis « Scanner calibré » et « Détour vers … » ; le nom du périphérique (`geo_scanner`), le scan sans carburant, et la livraison par le coffre Ender, qui n'ont été vérifiés que dans le code du mod et le simulateur.

## Stockage Functional Storage (Drawers)

Mods : Functional Storage 1.5.8 et Titanium 4.0.57 (1.21.1 NeoForge). **Rien à installer à la main** : la partie commence avec un coffre double, et la base passe aux Drawers toute seule après les machines.

- **Le passage du coffre double aux Drawers** : quand elle a de quoi fabriquer un Storage Controller, un Linking Tool, assez de Drawers pour tout ranger et 2 coffres, elle pose deux coffres de passage devant la base (z = 1 et 2), y vide le coffre double, le remplace par le Storage Controller, pose et relie les Drawers, y remet tout, puis reprend les coffres de passage. L'étape en cours est notée dans le fichier `depart` : un redémarrage au milieu reprend au même endroit. Journal : « Depot passe aux Drawers ». Ne touche pas aux coffres de passage pendant ce temps.
- **Partir directement avec un Storage Controller** reste possible (ancien départ) : il faut alors poser et relier les premiers Drawers toi-même, face vers l'arrière de la base (-z), et mettre un Linking Tool dans l'inventaire de la tortue.
- **Pose** : à son passage à la base, la pionnière pose les Drawers dans un massif derrière les fours (colonnes x = -2 à -7, rangée z = -1, couches y = 0 à 3, portée 8 du Controller) en passant par-dessus, puis relie chacun avec le Linking Tool. Journal : « Drawers : N pose(s), Controller A -> B cases ».
- **Cases** : un Drawer 2x2 a 4 cases, et **une case = un type d'objet** (jusqu'à 8 piles). La pionnière agrandit ensuite le massif au fil des passages : le dépôt garde 16 bûches pour les planches, **10 bûches de plus** (`K.STOCK_BUCHES`) sont réservées aux Drawers tant que le massif n'est pas plein (elle ne les cuit pas en charbon). Chaque fournée demande 10 bûches de la bûcheronne.
- **Pas de purge tant que le massif peut s'agrandir** : avec un Controller, « dépôt presque plein » (4 cases libres ou moins) ne déclenche plus les purges (lapis, terre, surplus de sable et de quartz, bâtons brûlés) : jeter le surplus d'un type ne libère pas sa case. Seul un massif **plein** (24 Drawers) les réactive, en dernier recours. Les plafonds des pommes et des graines de blé restent inchangés.
- **Doublons** : un `turtle.drop` (pionnière, bûcheronne, fermière) entre dans la **première case qui accepte**, dans l'ordre de liaison, sans chercher celle qui contient déjà l'objet : une case vidée plus tôt (stock tombé à 0) reçoit donc le dépôt suivant et l'objet apparaît dans deux cases. À chaque dépôt et à chaque passage à la base, la pionnière **regroupe** : chaque doublon passe par une case libre du coffre du haut (tampon, toujours rendu vide) et revient dans la case la plus proche du début. Les objets non empilables ne sont pas touchés. Journal : « Depot : N case(s) du Controller liberee(s) en regroupant les doublons ».
- **Controller sans case libre** : un objet refusé n'est **ni attendu ni perdu** : la tortue le garde sur elle, l'écrit une fois au journal (« le Controller n'a plus de case pour ... ») et le redépose dès qu'une case se libère ou que des Drawers sont posés. Si trop de types refusés s'accumulent sans bûches pour agrandir, son inventaire se remplit et elle ralentit : ajoute alors des Drawers à la main.
- **Agrandissement** : quand il reste 4 cases libres ou moins, elle fabrique 4 Drawers 2x2 (10 bûches en plus des 16 gardées : planches, 4 coffres, 4 Drawers) et les pose. Massif plein (24 Drawers) : le journal le dit.
- `pionniere stockage` force une passe de pose.
- **Retrait d'un objet** (essai de Frank, 23 déc. : drop et suck OK, `pushItems` du Controller vers lui-même KO, vers un coffre voisin OK) : le Controller pousse l'objet dans le **coffre du haut** (celui du charbon, qui sert de guichet), il est amené en case 1 puis aspiré par la tortue. Un seul point dans le code : `K.retirerDuControleur`. Seule la pionnière retire ; la bûcheronne et la fermière ne font que déposer (drop vers le Controller, validé).
- **À valider en jeu** : la pose des Drawers par-dessus le massif et leur liaison par la tortue.
