# Procédure d'installation d'une nouvelle partie

Ce document décrit, dans l'ordre, comment démarrer une partie du *Règne des robots* : le jeu et ses mods, le monde, le choix du site, la base, le kit de départ de la pionnière et ses programmes. Le détail du fonctionnement de la pionnière est dans [tortues/LISEZMOI.md](../tortues/LISEZMOI.md).

Les noms d'objets sont donnés en anglais, comme dans le jeu.

## En bref : l'installation en 9 gestes

1. Profil CurseForge 1.21.1 + NeoForge + les mods de la section 1.
2. Nouveau monde **Default**, graine `Claude AI`, Paisible, commandes activées (section 2).
3. Tape les 3 commandes de règles : `/difficulty peaceful`, `/gamerule doTraderSpawning false`, `/gamerule keepInventory true`. **Laisse le cycle jour/nuit actif.**
4. Choisis le site (plaine près d'une rivière), note les coordonnées de la tortue, tape le `/forceload` et le `/spawnpoint` (sections 3 et 4).
5. Pose le **Storage Controller** (dépôt), les 4 Drawers 2x2 reliés avec le Linking Tool, le coffre à cuire et le coffre carburant avec **192 charbons** (section 5).
6. Donne-toi le kit avec les `/give` de la section 6 et range-le **dans les Drawers** (clic droit sur un quart vide de la face avant, un type d'objet par quart ; le Controller n'accepte pas un objet neuf à la main). Seul le **Linking Tool** va dans l'inventaire de la tortue, qui le garde (la tortue, Chunky Mining Turtle, prend elle-même le reste au Controller). Remplis le Basic Fluid Tank de 3 seaux de lave avant de le ranger.
7. Nomme la tortue (`label set pionniere`) et installe les programmes avec `wget` (section 7).
8. Tape `maj` pour être sûr d'avoir la dernière version.
9. Tape **`pionniere base`** (section 8) et laisse faire : c'est la seule commande de production. Le fer et les diamants des futures tortues viennent du minage de la pionnière (galeries jusqu'à y ≈ -58, où les diamants abondent) ; rien à y mettre à la main.

---

## 1. Installer le jeu et les mods (CurseForge)

Crée un profil CurseForge **Minecraft 1.21.1** avec le chargeur **NeoForge**, puis ajoute les mods suivants.

| Mod | Version testée | Rôle |
|---|---|---|
| NeoForge | 21.1.268 | Chargeur de mods |
| CC:Tweaked | 1.122.0 | Tortues et ordinateurs. **Pas sur CurseForge** pour 1.21.1 : à prendre sur Modrinth et à glisser dans le dossier `mods` du profil |
| Advanced Peripherals | 0.7.62b | Chunky Turtle (charge les chunks autour de la tortue), détecteurs |
| Mekanism | 10.7.20.86 | Machines des tortues (Metallurgic Infuser, Enrichment Chamber, Basic Fluid Tank) ; les tortues gardent l'osmium, le cuivre et le reste utile |
| Mekanism Generators | 10.7.20.86 (**même version que Mekanism**) | Heat Generator (énergie du Metallurgic Infuser, alimenté par la lave) et Solar Generator (énergie de l'Enrichment Chamber) |
| Functional Storage | 1.5.7 | Storage Controller et Drawers : le dépôt de la base (section « Stockage ») |
| Titanium | 4.0.57 | Bibliothèque exigée par Functional Storage |
| Trash Cans (SuperMartijn642) | dernière 1.21.1 | Poubelle sous la tortue à la base |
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

Cherche une **plaine près d'une rivière**. Dans le chunk de la base ou les chunks voisins, il faut :

| Ressource | Pourquoi | Où |
|---|---|---|
| **Sable** | Verre pour les ordinateurs (la tortue le récolte seule jusqu'à 24 blocs de la base) | Plage de la rivière, à moins de 24 blocs |
| **Bois** | Charbon de bois, planches, coffres, établis | Quelques arbres proches |
| **Eau** | Obsidienne (eau sur lave) pour plus tard, source d'eau infinie | La rivière |

Conseils :

- **Oriente la tortue pour que la carrière s'éloigne de la rivière.** La carrière part **devant** la tortue et **vers sa droite** : si la rivière est de ce côté, l'eau coule dedans.
- Ne construis rien **à moins de 24 blocs** de la base à la hauteur juste au-dessus des coffres (la couche de voyage de la tortue) : elle creuse ce qui la gêne sur cette couche.
- Le sol sous la base doit être plat sur environ 8 blocs de large (fours à gauche, coffre à cuire à droite).

### Dégager le terrain avant `pionniere base`

Dégage à la main (avec une pelle ou une pioche, ou en créatif) le terrain autour de la tortue, avant de taper `pionniere base`. Les mesures sont **en blocs, vues depuis la tortue** (x = vers sa droite, z = devant elle ; derrière = le côté du dépôt et du central) :

| Zone | Gauche | Droite | Derrière | Devant | Hauteur |
|---|---|---|---|---|---|
| **Base** (coffres, fours, central, berceau) | 7 | 2 | 4 | 1 | 1 sous la tortue, 1 au-dessus (couloir des fours) |
| **Bois de la bûcheronne** (12 chênes) | | de 6 à 22 | de 8 à 20 | | sol plat, **ciel libre** au-dessus (au moins 8 blocs, sinon les arbres ne poussent pas) |
| **Voie** qui relie le bois à la base | | 3 | de 4 à 20 | | 2 blocs de haut |
| **Solar Generator** de l'Enrichment Chamber (x = -6, z = 4) | de 5 à 8 | | | de 3 à 5 | sol plat, **ciel libre** au-dessus : il ne produit rien à l'ombre d'un arbre (la tortue sait retirer des feuilles et des troncs juste au-dessus de lui, pas une construction) |

Autrement dit : un rectangle de **29 blocs de large** (7 à gauche, 22 à droite) sur **22 de long** (20 derrière, 1 devant et la case de la tortue), plat, sans arbre, sans eau ni lave, avec le ciel libre au-dessus. La **ferme des perles** (x 0 à 2, z -5 à -12) est creusée sous la base par la fermière : le sol y doit seulement être solide.

Ce qui est vraiment indispensable : le **berceau** (0, 0, -4) et ses voisins (1, 0, -4) et (-1, 0, -4), et la zone du bois. Sur la base elle-même, les tortues savent maintenant creuser le **naturel** (terre, herbe, sable, pierre, tronc, feuilles) pour se dégager, et jamais ce que la pionnière y a posé (coffres, fours, poubelle, central). Un terrain accidenté ou boisé ralentit donc plutôt qu'il ne bloque, mais une bûcheronne sans ciel libre ne récoltera rien : mieux vaut tout dégager.

### Source d'eau infinie (idée, pas encore utilisée par les programmes)

Avec **2 seaux d'eau**, creuse un trou de **2 × 2** d'un bloc de profondeur et verse un seau dans deux coins opposés : les 4 cases deviennent des sources, et on peut y puiser sans fin. Place-la **derrière et à gauche** de la base, hors de la carrière, par exemple à 4 ou 5 blocs derrière la tortue et 3 ou 4 blocs vers sa gauche, loin des fours. La tortue ne creuse jamais une colonne où il y a de l'eau, donc la source ne la gêne pas.

## 4. Noter la base

Une fois l'emplacement de la tortue choisi, appuie sur **F3** et note :

- les **coordonnées** de la case de la tortue : `X = ______  Y = ______  Z = ______`
  (monde de test « Claude AI » : base vers **X = -2254, Y = 65, Z = 3331**, biome *sparse_jungle*, près d'une rivière et d'une plage ; à préciser une fois la tortue posée)
- la **direction** vers laquelle elle regarde (la carrière) : `______` (North, South, East ou West)

Puis **charge en permanence les chunks de la base** (vanilla, pas de mod). Tout ce que les tortues utilisent autour de la base (sable à 24 blocs, ferme des perles, bûcheronne à 22 blocs) tient dans un carré de ±24 blocs, quelle que soit l'orientation de la tortue. Avec `X` et `Z` les coordonnées de la tortue notées plus haut :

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
                 [coffre carburant]          y = +1 : au-dessus de la tortue
[Storage Controller][    TORTUE     ] -> -> -> y =  0 : la carrière commence devant elle
                 [    poubelle    ]          y = -1 : sous la tortue
```

**Vue de dessus, sur la couche de la tortue (y = 0)** :

```
                       ↑ carrière (devant et vers la droite) ↑

 x = -5  -4  -3  -2  -1    0          +1
    [F] [F] [F] [F] [ ] [TORTUE]  [coffre à cuire]      z =  0
         [Drawers x=-2..-5][Storage Controller]          z = -1
                        [ordinateur central]             z = -2
                        [lecteur de disquette]           z = -3
                        [berceau : tortues neuves]       z = -4
```

| Élément | Position | Qui le pose |
|---|---|---|
| Storage Controller (dépôt) | derrière la tortue (0, 0, -1) ; la fermière et la bûcheronne y déposent de face. Un **coffre double** (qui prend aussi (1, 0, -1)) marche encore, sans Drawers | toi |
| 4 Drawers 2x2 (16 cases d'objets) | z = -1, x = -2 à -5, y = 0, reliés au Controller avec le Linking Tool (voir « Stockage ») | toi ; la pionnière ajoute les suivants (x jusqu'à -7, couches y = 0 à 3) |
| Coffre carburant (charbon) | au-dessus de la tortue (0, +1, 0) | toi, avec du charbon dedans |
| Poubelle (*Item Trash Can*) | sous la tortue (0, -1, 0) | la tortue, si elle l'a dans son inventaire |
| Coffre à cuire | à droite de la tortue (+1, 0, 0) | toi (c'est lui qui active l'atelier) |
| 4 fours | à gauche, x = -2 à -5 | la tortue, avec sa cobblestone |
| Passage | à gauche, x = -1 | **laisser vide** |
| Ordinateur central | derrière le coffre de dépôt (0, 0, -2) | la tortue (programme en cours d'écriture) |
| Lecteur de disquette | derrière l'ordinateur (0, 0, -3) | la tortue (programme en cours d'écriture) |
| Berceau | derrière le lecteur (0, 0, -4) | la tortue y pose les tortues qu'elle fabrique |
| Carrière | devant (z ≥ 1) et vers la droite (x ≥ 0) | la tortue |

Laisse **libres** : les 6 cases à gauche de la tortue, la couche juste au-dessus des fours (elle y passe pour remplir les fours) et la couche juste en dessous (elle y creuse un tunnel pour vider les fours), ainsi que les cases derrière le coffre de dépôt et la colonne à droite derrière la base (x = +1, z = -1 à -5) : la fermière y passe pour descendre à sa ferme, sous la base.

Tu peux poser la tortue **dans n'importe quel sens** une fois les coffres en place : à la base, elle fait un tour sur elle-même et retrouve son orientation grâce aux coffres.

## 6. Kit de départ de la pionnière

**La tortue elle-même :** une **Chunky Mining Turtle** : une Mining Turtle (avec pioche) à laquelle on ajoute un **Chunk Controller** d'Advanced Peripherals (un contrôleur dans l'établi avec la tortue). Ses deux emplacements d'amélioration sont alors pris (pioche + contrôleur) : elle charge le chunk où elle se trouve, même loin de toi, pendant ses galeries. Pour fabriquer elle échange le contrôleur contre son établi, puis le remet ; pour parler au central elle l'échange contre son modem (le contrôleur est alors retiré quelques instants, rien de grave). Une Mining Turtle sans contrôleur marche aussi (elle s'arrête alors quand son chunk se décharge, et reprend à ton retour).

**À ne pas oublier : 192 charbons (3 piles) dans le coffre carburant au-dessus de la tortue** (`/give @s minecraft:coal 192`). Pas dans la tortue : elle se sert dans ce coffre. Détails plus bas.

**Dans les Drawers** (tout le kit sauf le Linking Tool, qui reste dans l'inventaire de la tortue ; l'inventaire de la tortue est trop petit pour le reste). Chaque type d'objet occupe une case du Controller : le kit en prend 15 ou 16 des 16 du départ, et la pionnière agrandit le massif dès son premier passage (voir « Stockage ») :

| Objet | Quantité | Pourquoi |
|---|---|---|
| Crafting Table | 1 | Elle l'équipe sur son côté libre pour fabriquer fours, ordinateur, etc. (inutile si Crafty Mining Turtle) |
| Item Trash Can | 1 | Elle la pose sous elle et y vide ses déchets |
| Bucket (seau vide) | 1 | Récolte la lave comme carburant |
| Sand | 1 à 2 piles (64 à 128) | Verre pour les premiers ordinateurs |
| Logs (bûches, n'importe quel bois) | 16 à 32 | Charbon de bois ; elle en garde 16 au dépôt pour les planches et coffres |
| Redstone Dust | 5 | Ordinateur central et lecteur de disquette (3), ordinateurs de la bûcheronne et de la fermière (1 chacun) |
| Floppy Disk | 1 | Transmettre les programmes au central et aux nouvelles tortues |
| Wireless Modem | 1 | Le sien, pour parler au central. Il reste dans l'inventaire (voir Chunky Turtle plus bas) ; elle l'échange brièvement contre son contrôleur de chunks toutes les 5 minutes pour envoyer son état |
| Ender Pearl | 16 (une pile) | Une perle par modem sans fil (8 pierres + 1 perle) : ordinateur central, pionnière, 4 hôtes GPS, les premières tortues, plus une réserve. Voir plus bas |
| Ender Chest (Ender Storage) | 2 | Mineuse nomade : la pionnière les dépose au dépôt dès son premier passage, puis en reprend deux à la naissance de la mineuse : le 1er va à la mineuse, le 2e (même couleur) et sert de coffre jumeau à la base (voir « Mineuse nomade » plus bas) |
| Basic Fluid Tank (Mekanism) | 1, **rempli de 3 seaux de lave par toi** | Réserve de lave du Heat Generator du Metallurgic Infuser (la lave n'est pas consommée ; l'Enrichment Chamber, elle, marche au solaire). À l'installation : pose le tank, verse-y 3 Lava Bucket (clic droit), reprends-le (il garde son contenu) et mets-le au dépôt. La pionnière le pose au bord de l'atelier (x = -10, y = 1) et y puise un seau à la fois avec un Bucket vide (`turtle.place()`, validé en jeu le 23 déc.). À défaut, 3 Lava Bucket au dépôt marchent aussi. **Sans lave du tout** : 2 Solar Generators et 2 Basic Universal Cables au dépôt remplacent le tank (la base les prépare pour ses colonies) |
| Graines d'Ender Tendril | 4 | Culture de perles : la pionnière les donne à la première tortue fermière, qui les plante sous la base |
| Oak Sapling (pousse de chêne) | 16 | `pionniere base` les dépose au coffre de dépôt dès le premier passage ; la bûcheronne les reçoit à sa naissance (voir plus bas) |
| Dirt (terre) | 8 | Idem : sol des arbres de la bûcheronne |
| Linking Tool (Functional Storage) | 1 | Relie les nouveaux Drawers au Controller. **Dans l'inventaire de la tortue** : ni le Controller ni les Drawers ne l'acceptent à la main ; elle le garde sur elle. La base sait ensuite en fabriquer un de rechange (voir « Sugar Cane ») |
| Sugar Cane | 1 (facultatif) | Premier pied à planter au bord de l'eau, pour le papier. **Dans l'inventaire de la tortue** (les cases des Drawers du départ sont comptées). Sans elle, la gardienne cherche une canne sauvage sur la rive |

Au premier `pionniere base`, la tortue **prend elle-même au dépôt (Controller ou coffre)** les cinq objets qu'il lui faut sur elle (Crafting Table, Item Trash Can, Bucket, Wireless Modem, Chunk Controller s'il n'est pas déjà monté) ; tout le reste (sable, bûches, redstone, perles, coffres Ender, graines, pousses, terre, disquette) reste au dépôt et est pris au moment du besoin. Une à deux piles de sable du dépôt sont aussi prises sur elle pour être cuites en verre. Le contrôle du kit compte le dépôt et l'inventaire.

Pas besoin de cobblestone : elle garde celle de sa carrière (8 par four, 32 pour les 4 fours).

**Pas de fer ni de diamants dans le kit.** Chaque tortue fabriquée coûte 7 lingots de fer et 3 diamants (plus 1 redstone, déjà dans le kit). Ils viennent du **minage de la pionnière** : ses galeries descendent jusqu'à y ≈ -58, où fer et diamants sont courants ; elle cuit le minerai de fer dans ses fours et range le tout au dépôt. Les tortues sont fabriquées au fil des retours à la base, dès que le dépôt a de quoi (une à la fois, la bûcheronne d'abord, puis la fermière). Seul le charbon est rare au début : c'est pour cela que la bûcheronne passe en premier. Pour tester l'usine sans attendre, mets du fer et des diamants au coffre de dépôt (voir plus bas).

### Bûcheronne : charbon de bois en boucle fermée (PR 35)

La première tortue que fabrique `pionniere base` (avant la fermière : le charbon renouvelable est prioritaire) cultive 12 chênes **derrière la base** et rapporte des bûches au dépôt ; la pionnière les cuit en charbon de bois. Ce dont elle a besoin (avec `pionniere base`, les pousses et la terre du kit sont déposées au coffre de dépôt au premier passage ; le fer et les diamants viennent du minage, voir plus haut) :

| Objet | Quantité | Pourquoi |
|---|---|---|
| Oak Sapling (pousse de chêne) | 16 | Données à la bûcheronne à sa naissance : elle plante 12 arbres, le reste sert de réserve (les feuilles en rendent ensuite) |
| Dirt (terre) | 8 | Données aussi : elle s'en sert pour refaire le sol d'un emplacement en pierre, sable, eau ou trou |
| Iron Ingot | 7 | La Mining Turtle (chaque tortue en coûte 7) : **vient du minage** |
| Diamond | 3 | La pioche : **vient du minage** |
| Redstone Dust | 1 | L'ordinateur de la tortue (celui du kit en compte 1 par tortue) |
| Logs (bûches) | 3 | Un coffre (2 bûches) et les bâtons de la pioche (1 bûche) : les 16 bûches du kit suffisent |

Pousses et terre sont dans le kit (section suivante). Pour tester la bûcheronne tout de suite, sans attendre le minage, donne aussi `/give @s minecraft:iron_ingot 7` et `/give @s minecraft:diamond 3` (à mettre au coffre de dépôt).

**Pas de hache** : une pioche casse le bois sans problème (la tortue ne regarde pas l'outil, et la vitesse ne compte pas), et son côté libre reste pour le modem.

**Le terrain** : la bûcheronne a besoin d'un terrain à peu près dégagé de x = 8 à 22 et de z = -8 à -20 (coordonnées de la base), avec le ciel libre au-dessus. La ferme des perles (puits en x = 1, salle sous x 0..2, z -5..-12) lui est interdite : elle n'y creuse jamais et reste dans sa voie à x = 3.

Avec `pionniere base` (section 8), tout est enchaîné : tu n'as rien d'autre à taper. À la main, sinon : `pionniere tortue bucheronne`, puis `pionniere atelier veille` pour que la pionnière cuise les bûches toute seule (elle repasse toutes les 10 min). Détails dans `tortues/LISEZMOI.md`, section 11.

### Tout obtenir avec /give (monde en survie, triches activées)

Tape ces commandes dans le chat, de préférence avant de quitter le mode créatif ou tant que les triches sont activées. Elles te donnent la tortue, le kit et tout ce qu'il faut pour la base.

**La tortue et la base :**

```
/give @s computercraft:turtle_normal 1
/give @s minecraft:diamond_pickaxe 1
/give @s minecraft:crafting_table 2
/give @s minecraft:chest 3
/give @s minecraft:coal 192
/give @s minecraft:water_bucket 2
/give @s minecraft:white_bed 1
/give @s advancedperipherals:chunk_controller 1
```

Pour obtenir la **Chunky Mining Turtle**, pose la tortue et la pioche en diamant côte à côte dans un établi : la tortue ressort avec la pioche montée. Refais l'opération avec cette tortue et le contrôleur de chunks : elle ressort avec les deux. (Si une commande répond « Unknown item », tape `/give @s advancedperipherals:` puis Tab.) Les 3 coffres sont le dépôt, le coffre carburant et le coffre à cuire. Mets les 192 charbons dans le coffre carburant. Les 2 seaux d'eau servent à la source infinie, et le lit sert de point de réapparition.

**Le Storage Controller et les 4 Drawers, à poser (section 5) :**

```
/give @s functionalstorage:storage_controller 1
/give @s functionalstorage:oak_4 4
```

Relie chaque Drawer au Controller avec le Linking Tool (clic droit sur le Controller, puis sur chaque Drawer, voir « Stockage »). Le Controller est à portée de 8 blocs des Drawers.

**Le kit, à ranger dans les Drawers (clic droit sur la face avant, un type par quart) :**

```
/give @s trashcans:item_trash_can 1
/give @s minecraft:bucket 1
/give @s minecraft:sand 128
/give @s minecraft:oak_log 32
/give @s minecraft:redstone 5
/give @s computercraft:disk 1
/give @s computercraft:wireless_modem_normal 1
/give @s minecraft:ender_pearl 16
/give @s endertendril:ender_tendril_seed 4
/give @s enderstorage:ender_chest 2
/give @s mekanism:basic_fluid_tank 1
/give @s functionalstorage:linking_tool 1
/give @s minecraft:oak_sapling 16
/give @s minecraft:dirt 8
```

Le Basic Fluid Tank arrive **vide** : pose-le, verse 3 seaux de lave (`/give @s minecraft:lava_bucket 3`, clic droit sur le tank), casse-le (il garde son contenu) et mets-le dans le dépôt. Les deux coffres Ender donnés ainsi ont la même couleur par défaut (ils partagent donc leur contenu). Si la commande refuse l'identifiant, tape `/give @s enderstorage:` puis Tab.

Le second établi donné plus haut va aussi dans le coffre de dépôt. Si une commande répond « Unknown item », tape le début de l'identifiant (par exemple `/give @s endertendril:`) et appuie sur **Tab** : le jeu propose les noms exacts.

### Pourquoi ces quantités de perles

En Paisible, aucun Enderman : les seules perles sont celles du kit, puis celles de la culture d'Ender Tendril, qui pousse lentement. Le kit doit donc couvrir les premiers modems sans fil, avant que la culture produise :

| Besoin | Perles |
|---|---|
| Ordinateur central | 1 |
| Pionnière | 1 |
| Constellation GPS (4 ordinateurs au minimum pour trianguler) | 4 |
| Premières tortues fabriquées par l'usine (5 ou 6 prévues) | 6 |
| Réserve (casse, perte, test) | 4 |
| **Total** | **16** |

Le modem sans fil normal (*Wireless Modem*) accepte n'importe quelle perle de l'Ender (tag `c:ender_pearls`). L'*Ender Modem* (portée illimitée) demande 8 lingots d'or et un œil de l'Ender (poudre de blaze + perle) : avec le mod Enriching Blaze Powder, la pionnière le fabrique toute seule pour le central (un seul suffit : le récepteur Ender entend la pionnière à toute distance), dès que le dépôt a l'or et l'œil ou de quoi le faire.

**Chunky Turtle** : le contrôleur de chunks d'Advanced Peripherals se fabrique avec 4 lingots de fer, 4 redstone et **1 œil de l'Ender**. En Paisible, un œil demande une perle et de la poudre de blaze, que donne le mod Enriching Blaze Powder (bloc de redstone cuit) : les yeux sont donc fabricables, et la pionnière garde déjà de la poudre de côté pour eux. Pour le kit, on donne directement le contrôleur (`/give @s advancedperipherals:chunk_controller 1`). La documentation d'Advanced Peripherals indique que la Chunky Turtle ne charge que **le chunk où elle se trouve** (désactivable dans la configuration du mod) : d'où le `/forceload` de la base (section 4) et le contrôleur réservé à la pionnière.

**Dans le coffre carburant (au-dessus) :** 192 charbons (3 piles). C'est sa seule source de carburant au départ : elle s'y sert toute seule, même avec un réservoir vide. La tortue **et** les fours s'y servent. Elle fait le plein jusqu'à 2000 unités (25 charbons) et laisse toujours **32 charbons aux fours** quand son trajet n'en demande pas plus. Le départ consomme beaucoup : la récolte de sable seule prend 15 à 25 charbons, et cuire 256 sables en prend 32. Avec moins de 3 piles, les fours s'arrêtent avant la fin. Ensuite, le charbon trouvé en creusant et le charbon de bois cuit avec les bûches reviennent dans ce coffre.

**Ce que tu poses toi-même (pour l'instant) :** coffre de dépôt derrière, coffre carburant au-dessus, coffre à cuire à droite. Plus tard, elle fabriquera ses coffres.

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

`maj` ne touche jamais à `startup.lua` ni aux fichiers d'état : un chantier en cours reprend normalement. Pour tester une branche avant la fusion : `maj pionniere <nom-de-la-branche>`.

### En dépannage : glisser-déposer

Si la tortue n'a pas accès à Internet (HTTP désactivé), télécharge `tortues/pionniere.lua` et `tortues/maj.lua` depuis GitHub (bouton *Download raw file*), ouvre la tortue dans Minecraft et fais glisser les fichiers depuis l'explorateur Windows sur sa fenêtre. CC:Tweaked les copie tout seul. Tape `ls` pour vérifier.

## 8. Lancer la pionnière

Toutes les commandes se tapent dans la tortue.

| Commande | Ce qu'elle fait |
|---|---|
| **`pionniere base`** | **LA commande à taper après l'installation.** Elle fait tout seule, dans l'ordre : atelier (établi, 4 fours), récolte de sable, cobblestone minée au besoin, ordinateur central et modem, puis **minage en galeries sans fin** (fer, diamants, charbon). À chaque retour à la base (inventaire plein, carburant bas), elle fabrique aussi **la bûcheronne, puis la fermière** (une tortue par passage), dès que le dépôt a 7 lingots de fer, 3 diamants et 1 redstone pour la tortue (fer et diamants viennent de sa mine ; tu peux aussi les y mettre). Les galeries partent du puits dans quatre directions (avant, droite, arrière, gauche, 120 blocs chacune), puis la croix est rallongée de 60 blocs par bras à chaque tour. Elle ne repart de la base qu'avec l'aller-retour plus 300 de carburant de réserve, sinon elle attend le charbon de bois. Elle alterne entre trois réseaux : **profond** (y ≈ -57 : diamants, redstone), **haut** (y ≈ 24 : fer, un peu de charbon) et **or** (y ≈ -16, pic de l'or : les 32 lingots des 4 hôtes GPS). Elle monte au réseau haut tant qu'il manque du fer pour les tortues, ou du charbon avant la bûcheronne, et ensuite chaque fois que le fer du dépôt passe sous 32 lingots (jusqu'à 64) pour garder une réserve. Tant que le Geo Scanner n'est pas fait et que la redstone du dépôt est sous 46, elle reste au fond (la redstone n'est qu'au fond), avant même l'or. Les machines Mekanism (Heat Generator, Metallurgic Infuser) n'attendent plus la fin du GPS : seulement les trois tortues. Une fois fer des tortues, diamants et charbon assurés, elle va au niveau de l'or (avant la réserve de fer, qui n'attend rien de précis) tant que la constellation GPS n'est pas complète et que le dépôt a moins d'or que ce qu'il reste à fabriquer (8 lingots par hôte restant, plus 8 pour le modem Ender du central s'il manque). L'écran du central affiche `minage haut`, `minage profond` ou `minage or`. Applicable par `maj` dans une partie en cours : rien à reconstruire Reprise automatique après un redémarrage, étape par étape ; ce qui manque est attendu ou cherché, jamais un abandon |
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
| `pionniere atelier veille` | Reste à la base et repasse toutes les 10 min : cuit les bûches de la bûcheronne, récolte du sable si besoin |
| `maj` | Met les programmes à jour depuis GitHub |
| `maj disquette` | Prépare une disquette d'installation pour une tortue neuve (lecteur de disquette à côté) |

**Ctrl+T** maintenu arrête un programme. Au redémarrage, la tortue attend 3 secondes avant de reprendre son chantier : **Ctrl+T** pendant ce temps annule la reprise.

### Démarrage automatique : `pionniere base`

Une fois le kit, les coffres et les programmes en place (sections 5 à 7), **tape `pionniere base`** et laisse faire. Rien d'autre à lancer : ni `central`, ni `tortue`, ni `galeries`. Garde le cycle jour/nuit actif (voir section 2) et passe le monde en 24/7 quand tu veux : un redémarrage reprend à la bonne étape.

**Vérification du kit (premier départ seulement).** Dès que tu tapes `pionniere base` pour la première fois, la tortue contrôle son kit et sa base d'après la section 6 et écrit le résultat à l'écran :

- **INDISPENSABLE** (elle attend, tu complètes, elle revérifie toute seule toutes les 10 secondes) : coffre de dépôt derrière elle, coffre carburant au-dessus, au moins 32 charbons, une crafting table, au moins 3 redstone, une disquette, au moins 1 perle de l'Ender, au moins 6 bûches (3 d'une même sorte par tortue à fabriquer) et au moins 12 pousses de chêne (les 12 arbres de la bûcheronne).
- **Facultatif** (simple avertissement, elle continue) : charbon sous 192, redstone sous 5, perles sous 16, bûches sous 16, sable, pousses sous 16, terre, graines d'Ender Tendril, seau, poubelle, modem sans fil, contrôleur de chunks, Basic Fluid Tank de lave (ou 3 Lava Bucket).

Si tu quittes pendant l'attente, `pionniere reprendre` refait la vérification. `pionniere base tant-pis` continue malgré les manques. Aucune vérification à une reprise après redémarrage ni sur une base déjà avancée (central, sablière ou usine déjà commencés) : le kit est alors consommé.

Ordre des tortues : la **bûcheronne** d'abord (charbon de bois renouvelable : le charbon est la ressource la plus rare), puis la **fermière** (perles pour les modems). Les deux attendent d'avoir 7 fer + 3 diamants chacune ; compte quelques heures de minage pour la première, plus pour la seconde.

Ce qu'elle ne peut pas faire seule : un monde où manquent le sable, le bois ou l'eau près de la base (section 3), ou 192 charbons absents du coffre carburant. Si une étape bloque faute de ressource, elle l'écrit à l'écran (et sur le central) puis réessaie toutes les 10 minutes.

### Ordre à la main (pour tester une brique)

1. `pionniere 5 5 9` : une petite carrière. Elle pose la poubelle, creuse, et ramène de la cobblestone et les premiers minerais. À son retour, comme le coffre à cuire est là, elle équipe l'établi, fabrique et pose les 4 fours, y met le sable du kit et les bûches, puis part chercher du sable si le stock baisse.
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

Les 2 Ender Chests du kit sont **facultatifs** : sans eux, la base essaie de les fabriquer (voir `tortues/LISEZMOI.md`, section « Laine et Ender Chests »), mais la mineuse naît bien plus tard.

Au lieu de rentrer à la base quand son inventaire est plein ou son carburant bas, la pionnière peut porter un coffre Ender (mod Ender Storage) : elle le pose sur place (au-dessus d'elle), y vide son stock, y prend du charbon qu'elle brûle, puis le casse et le reprend. Un coffre de même couleur à la base partage son contenu : celui qui tient la base le vide dans le dépôt et y met du charbon.

- **Activer** : arrête-la (Ctrl+T) quand elle mine en galeries, puis tape `pionniere nomade`. Elle doit porter un coffre Ender (le 2e du kit est au dépôt : pose-le à côté du dépôt avec un coffre quelconque à vider). `pionniere nomade arret` annule, seulement tant qu'elle est au premier hub.
- **Charbon** : il doit être en tête du coffre jumeau. Vide-le entièrement, puis remets-y du charbon d'abord. Sans charbon, elle attend sur place et le central affiche « coffre:attente ».
- **Sans fin** : quand les quatre bras d'un tronc (hub) sont finis, elle creuse jusqu'au hub voisin (grille en spirale, espacement 2 x (bras + branche) + 3) et recommence. Elle reste sur le réseau (niveau) où elle se trouve quand tu l'actives.
- **Vérifié par lecture du code, pas encore en jeu** : l'identifiant `enderstorage:ender_chest`, l'accès des tortues au coffre, et le fait qu'un coffre cassé se rend avec sa couleur.

### La relève : la mineuse nomade est fabriquée par l'usine

Après la bûcheronne et la fermière, l'usine fabrique une 3e tortue, la **mineuse** (même coût : 7 fer, 3 diamants). Dès qu'elle est née, la pionnière **ne mine plus** : elle devient la gardienne de la base (fours, sable, central, usine) et sert le coffre jumeau.

- **Dotation de la mineuse** : 1 coffre Ender (le 1er du kit), le **contrôleur de chunks de la pionnière** (elle le retire de son côté et le lui cède, pour que la mineuse reste chargée loin de la base : la pionnière garde son modem), 16 charbons et un modem sans fil si possible. La pionnière garde le 2e coffre Ender : c'est le jumeau.
- **Démarrage de la mineuse** : la disquette du central ne peut pas porter `pionniere.lua` (trop gros) : un petit programme `mineuse.lua` le télécharge avec `maj mineuse` au premier démarrage (il faut Internet dans le jeu), puis lance `pionniere mineuse`. Elle s'oriente avec le lecteur de disquette voisin et creuse à l'opposé de la base : son puits est à 5 blocs de celui de la pionnière, mais son niveau est 4 blocs plus haut (fond + 9, au lieu de fond + 5), pour que les galeries ne se recoupent pas.
- **Coffre jumeau** : la gardienne le pose en (0, 0, -5), derrière le berceau, et le sert par le couloir du dessus toutes les 5 minutes : elle le vide (le stock va au dépôt, le minerai aux fours, le charbon au coffre carburant) puis y remet jusqu'à 128 charbons EN TÊTE, sans entamer les 32 réservés aux fours. Sans charbon, la mineuse attend sur place et le central affiche `coffre:attente`.
- **Sur ta partie en cours** : `maj` sur la pionnière suffit. Les coffres Ender doivent être dans son inventaire (2). Elle fabriquera la mineuse quand le dépôt aura le fer et les diamants.
- **Contrôleur de chunks de la mineuse** : la pionnière lui cède le sien à sa naissance (ou en prend un au dépôt) et l'écrit au journal s'il n'y en a pas. Sans contrôleur, la mineuse s'arrête loin de la base dès que son chunk est déchargé. Si elle n'en a pas, elle le **demande** à chaque échange (une *cobbled deepslate* déposée dans le coffre Ender, et un signal au central) ; la gardienne, qui lit le coffre toutes les 5 minutes, lui en envoie un par le coffre jumeau : le sien, un du dépôt, sinon elle **le fabrique** (4 lingots de fer, 4 redstone, 1 œil de l'Ender ; disposition à confirmer en jeu, deux sont essayées). La demande est retenue jusqu'à ce que la mineuse ait pris le contrôleur (un seul est fabriqué par demande) et la mineuse l'équipe à son échange suivant. `pionniere controleur` (Ctrl+T sur la gardienne, puis `pionniere reprendre`) force l'envoi. Chaque redémarrage de la mineuse écrit au journal ce qu'elle porte et sa position dans le repère de la base.
- **Changement de niveau (fer en haut, diamants au fond)** : la mineuse ne voit pas le dépôt, c'est la gardienne qui décide. À chaque service, elle applique la règle habituelle (fer sous 32 : haut, jusqu'à 64) et, si la mineuse doit changer de niveau, glisse des cobblestones dans le coffre jumeau : **une** = niveau haut (fer), **deux** = niveau de l'or (fond + 41, tant que le GPS manque d'or). À la fin de chaque tronc, la mineuse fait un échange, lit le coffre et, si le voeu a changé (et après au moins 150 étapes sur son niveau), creuse un puits jusqu'à l'autre niveau (fond + 81 pour le haut, fond + 41 pour l'or) et y commence un hub, ou reprend celui qu'elle y avait laissé. Chaque niveau garde sa progression. Elle ne dépose jamais de cobblestone elle-même (elle en garde 64 et jette le reste), donc le signal est sans ambiguïté.

### Sugar Cane : papier et Linking Tool de rechange

Une fois la mineuse née, la gardienne (la pionnière restée à la base) cultive elle-même la Sugar Cane, **au bord de l'eau naturelle** : ni seau, ni bassin, ni terre à fournir.

- **Trouver la rive** : elle vole à y = 5 (au-dessus des Drawers et des hôtes GPS), sonde le sol toutes les 6 cases, au plus à 24 blocs de la base, hors de la base et de la plantation de la bûcheronne. Budget total : 3000 de carburant, une seule fois.
- **Planter** : jusqu'à 3 pieds, avec la canne du dépôt ; s'il n'y en a pas, elle cherche une canne sauvage sur la rive et la replante.
- **Couper** : toutes les 2 heures au plus tôt (le délai double si rien n'a poussé), en laissant toujours le pied, et seulement s'il manque des cannes.
- **Fabriquer** : 5 papier, 2 lingots d'or, 1 diamant et 1 Drawer donnent un **Linking Tool de rechange**, laissé au dépôt pour la première colonie. Elle laisse 8 lingots d'or et 4 diamants au dépôt.
- **S'arrêter** : avec le Linking Tool de rechange et 4 cannes au dépôt, plus aucune sortie. Elle ne sort pas non plus s'il y a moins de 64 charbons au coffre du haut. `pionniere cannes` passe outre si elle a déjà 1500 de carburant, et affiche toujours un **bilan** : ce qu'elle a fait, ou pourquoi elle ne sort pas.

Commandes : `pionniere journal` (lignes « Sugar Cane »), et `pionniere cannes` pour une sortie tout de suite (sur la gardienne au repos : Ctrl+T, `pionniere cannes`, puis `pionniere reprendre` ; son chantier est gardé). À vérifier en jeu : la plantation avec `placeDown`, la pousse loin d'un joueur, et si le Controller accepte le Linking Tool déposé par la tortue (sinon elle le garde sur elle).

### Le Geo Scanner : miner sans deviner

Une fois la mineuse née, la gardienne fabrique un **Geo Scanner** (Advanced Peripherals) dès que le dépôt a de quoi : 4 diamants, 10 lingots de fer, 8 stone, 6 cobblestone, 1 quartz et 30 redstone (en plus des 16 de réserve ; la poudre de blaze laisse ces 30 redstone tant que le scanner n'est pas fait). Elle le pose en première case du coffre jumeau, et la mineuse le prend à son prochain échange : **rien à faire à la main**, et elle continue de miner comme avant tant qu'elle ne l'a pas.

- **Avec le scanner**, elle ne creuse plus de branches : seulement le tronc. Tous les 8 blocs de tronc, elle scanne un cube de 17 blocs (gratuit, aucun carburant), puis, en passant devant un minerai, fait un détour droit jusqu'à lui (de côté, puis en hauteur, jusqu'à 14 cases au plus), suit son filon et revient par le même chemin. Pas de détour s'il y a de l'eau, de la lave ou de la roche-mère sur le trajet, ni si le carburant ne suffit pas pour revenir.
- **Orientation** : le scanner donne des positions dans les axes du monde, pas ceux de la tortue. Au premier scan, elle pose une cobblestone devant elle, la repère au scan et la reprend (journal : « Scanner calibré : mon avant regarde vers le nord »).
- **Côté** : le scanner prend la place du contrôleur de chunks (ou du modem) le temps du scan, puis tout est remis.
- **À vérifier en jeu après `maj`** : « Geo Scanner pret » au journal de la pionnière, « Geo Scanner recu par le coffre Ender » au journal de la mineuse (`pionniere journal`), puis « Scanner calibré » et « Détour vers … » ; le nom du périphérique (`geo_scanner`), le scan sans carburant, et la livraison par le coffre Ender, qui n'ont été vérifiés que dans le code du mod et le simulateur.

## Stockage Functional Storage (Drawers)

Mods : Functional Storage 1.5.7 et Titanium 4.0.57 (1.21.1 NeoForge). Le dépôt peut être un **Storage Controller** au lieu d'un coffre ; sans Controller, rien ne change.

- **Installation (toi)** : pose le Storage Controller **à la place du coffre de dépôt** (derrière la tortue), puis 4 Drawers 2x2 (`/give @s functionalstorage:oak_4 4`) aux **premières places du massif** (x = -2 à -5, z = -1, y = 0, 1 Drawer par colonne), relie-les avec le Linking Tool (clic droit sur le Controller, puis sur chaque Drawer), et range **tout le kit dans les Drawers** (16 cases d'objets : clic droit sur un quart vide de la **face avant**, un type d'objet par quart ; un clic droit sur le Controller n'accepte que ce qu'il contient déjà). **Oriente les Drawers face à l'arrière de la base (vers -z)** : l'avant donnerait sur les fours, inaccessible. Le **Linking Tool** va dans l'inventaire de la tortue (ni le Controller ni les Drawers ne l'acceptent à la main) ; elle le garde sur elle, et prend au Controller le reste quand il lui en faut. Le Linking Tool d'une colonie est fabriqué par la gardienne (voir « Sugar Cane »).
- **Pose** : à son passage à la base, la pionnière pose les Drawers dans un massif derrière les fours (colonnes x = -2 à -7, rangée z = -1, couches y = 0 à 3, portée 8 du Controller) en passant par-dessus, puis relie chacun avec le Linking Tool. Journal : « Drawers : N pose(s), Controller A -> B cases ».
- **Départ (simulé, 23 déc.)** : un Drawer 2x2 a 4 cases, et **une case = un type d'objet** (jusqu'à 8 piles). Les 4 Drawers du départ donnent donc 16 types, et le kit en remplit déjà 15 ou 16. La pionnière agrandit le massif **dès son premier passage** : le dépôt garde 16 bûches pour les planches, **10 bûches de plus** (`K.STOCK_BUCHES`) sont réservées aux Drawers tant que le massif n'est pas plein (elle ne les cuit pas en charbon), et les 32 bûches du kit suffisent pour la première fournée (16 cases de plus, 32 au total). Ensuite chaque fournée demande 10 bûches de la bûcheronne.
- **Pas de purge tant que le massif peut s'agrandir** : avec un Controller, « dépôt presque plein » (4 cases libres ou moins) ne déclenche plus les purges (lapis, terre, surplus de sable et de quartz, bâtons brûlés) : jeter le surplus d'un type ne libère pas sa case. Seul un massif **plein** (24 Drawers) les réactive, en dernier recours. Les plafonds des pommes et des graines de blé restent inchangés.
- **Doublons** : un `turtle.drop` (pionnière, bûcheronne, fermière) entre dans la **première case qui accepte**, dans l'ordre de liaison, sans chercher celle qui contient déjà l'objet : une case vidée plus tôt (stock tombé à 0) reçoit donc le dépôt suivant et l'objet apparaît dans deux cases. À chaque dépôt et à chaque passage à la base, la pionnière **regroupe** : chaque doublon passe par une case libre du coffre du haut (tampon, toujours rendu vide) et revient dans la case la plus proche du début. Les objets non empilables ne sont pas touchés. Journal : « Depot : N case(s) du Controller liberee(s) en regroupant les doublons ».
- **Controller sans case libre** : un objet refusé n'est **ni attendu ni perdu** : la tortue le garde sur elle, l'écrit une fois au journal (« le Controller n'a plus de case pour ... ») et le redépose dès qu'une case se libère ou que des Drawers sont posés. Si trop de types refusés s'accumulent sans bûches pour agrandir, son inventaire se remplit et elle ralentit : ajoute alors des Drawers à la main.
- **Agrandissement** : quand il reste 4 cases libres ou moins, elle fabrique 4 Drawers 2x2 (10 bûches en plus des 16 gardées : planches, 4 coffres, 4 Drawers) et les pose. Massif plein (24 Drawers) : le journal le dit.
- `pionniere stockage` force une passe de pose.
- **Retrait d'un objet** (essai de Frank, 23 déc. : drop et suck OK, `pushItems` du Controller vers lui-même KO, vers un coffre voisin OK) : le Controller pousse l'objet dans le **coffre du haut** (celui du charbon, qui sert de guichet), il est amené en case 1 puis aspiré par la tortue. Un seul point dans le code : `K.retirerDuControleur`. Seule la pionnière retire ; la bûcheronne et la fermière ne font que déposer (drop vers le Controller, validé).
- **À valider en jeu** : la pose des Drawers par-dessus le massif et leur liaison par la tortue.
