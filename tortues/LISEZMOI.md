# Tortue pionnière : carrière (brique 1) et atelier de fours (brique 2)

Programme de la tortue : `pionniere.lua` (il crée lui-même `startup.lua`).

## 1. Copier le programme dans la tortue

**Depuis GitHub (le plus simple)** : dans la tortue, tape
`wget run https://raw.githubusercontent.com/ftibo33/regne-des-robots/main/tortues/maj.lua pionniere`
Ensuite, pour récupérer les dernières versions après une fusion, tape juste `maj` (détails dans le README à la racine).

**En dépannage : glisser-déposer.** Télécharge `pionniere.lua`, ouvre la tortue (clic droit) dans Minecraft, puis fais glisser le fichier depuis l'explorateur Windows sur la fenêtre de la tortue. CC:Tweaked le copie tout seul. Tape `ls` pour vérifier qu'il est là.

**Sinon, par les dossiers du monde.** Dans la tortue, tape `id` pour connaître son numéro, puis `label set pionniere` (et crée un fichier bidon avec `edit test` puis Ctrl, Save, pour que le dossier existe). Copie ensuite `pionniere.lua` dans :
`curseforge\minecraft\Instances\<ton profil>\saves\<ton monde>\computercraft\computer\<id>\`

Pense à donner un nom à la tortue (`label set pionniere`) : une tortue nommée garde ses fichiers et son carburant quand on la casse et qu'on la ramasse.

## Kit de départ (proposé)

Ce que tu donnes à la pionnière au départ. Les lignes marquées *(hypothèse)* sont des propositions à valider.

**Dans l'inventaire de la tortue :**

| Objet | Pourquoi |
|---|---|
| *Mining Turtle* nommée `pionniere` | La pioche pour creuser. |
| 1 établi (*Crafting Table*) | Elle l'équipe elle-même sur son côté libre pour fabriquer ses fours (et plus tard le reste). Une *Crafty Mining Turtle* marche aussi. |
| 1 poubelle (*Item Trash Can*) | Elle la pose sous elle. |
| 1 seau vide | Récolte de lave comme carburant. |
| 1 à 2 piles de sable | Verre pour les premiers ordinateurs. |
| 16 à 32 bûches *(hypothèse)* | Charbon de bois. Elle en garde 16 au dépôt pour les planches, coffres et établis plus tard. |

Pas besoin de cobblestone : elle garde celle de sa carrière (32 pour 4 fours). Pour tester l'atelier seul, donne-lui 32 cobblestone.

**Autour d'elle, posés par toi pour l'instant** *(hypothèse : plus tard elle fabriquera ses coffres)* :

- un coffre de dépôt **derrière** ;
- un coffre carburant **au-dessus**, avec 32 charbons ou plus (tortue **et** fours s'y servent) ;
- un coffre à cuire **à droite** (c'est lui qui active l'atelier) ;
- **6 cases libres à gauche** pour les fours.

**Le site** : sur ta plage, c'est bon. Rien n'est jamais creusé sous les coffres, la poubelle ou les fours, donc le sable ne tombe pas. Oriente la tortue pour que la carrière (devant elle et vers sa droite) s'éloigne de la rivière, sinon l'eau coule dedans.

## 2. Installer la base (monde créatif de test)

**Il faut une tortue avec une pioche** : une *Mining Turtle* (ou *Advanced Mining Turtle*). Une tortue sans outil peut avancer dans l'air mais ne peut rien creuser. Le programme vérifie maintenant ça au lancement.

**Quel monde pour tester ?** Un monde **normal** (type *Default*) en créatif, pas un monde plat. En superflat, la roche-mère est à 4 blocs sous l'herbe : la tortue ne peut creuser qu'une couche, puis s'arrête (`Roche-mere atteinte`). Si tu veux quand même tester en superflat, lance `pionniere 5 5 3`.

```
        [coffre carburant]          <- au-dessus de la tortue (charbon)
[coffre de dépôt] [TORTUE] → → →    la carrière commence devant elle
                  [poubelle]        <- sous la tortue (mod Trash Cans)
```

Vue de dessus, sur la couche de la tortue (la carrière part vers le haut du schéma) :

```
                 ↑ carrière ↑
[F][F][F][F][ ] [TORTUE] [coffre à cuire]
 fours        passage    (à sa droite)
                [coffre de dépôt]
```

- Un **coffre derrière** la tortue : elle y dépose ses ressources.
- Un **coffre au-dessus** (facultatif) avec du charbon : elle y fait le plein à chaque retour.
- Une **poubelle sous la tortue** (Item Trash Can ou Ultimate Trash Can du mod Trash Cans). Le plus simple : laisse-la dans l'inventaire de la tortue, elle creuse le bloc sous elle et la pose toute seule au lancement d'un chantier. Tu peux aussi la poser toi-même à cet endroit. Pas à côté du coffre de dépôt : la tortue vide ses déchets vers le bas.
- Donne-lui **un seau vide** (elle récoltera la lave comme carburant) et quelques charbons, puis `refuel all`.
- La carrière s'étend devant la tortue et **vers sa droite**.

## 3. Lancer

```
pionniere 5 5 9
```
= 5 blocs de large (vers la droite), 5 de long (devant), 9 de profondeur (sa propre couche comprise). Commence petit pour le test. Autres commandes : `pionniere reprendre` et `pionniere annuler`.

## 4. Ce qu'il faut tester

1. **Minage et tri** : elle creuse 3 couches à la fois, jette terre, gravier, pierre, andésite, etc. et **tout ce qui vient de Mekanism**, garde une pile de cobblestone sur elle, dépose le reste (charbon, fer, sable, diamants…).
2. **Poubelle** : au lancement, elle affiche « Poubelle sous la base ». En chantier, elle garde ses déchets sur elle (plus rien au sol) et rentre les vider dans la poubelle quand son inventaire est plein. Sans poubelle, elle les jette au sol comme avant.
3. **Retour** : mets une petite carrière avec peu de charbon, ou laisse-la remplir son inventaire. Elle doit rentrer, vider, faire le plein et repartir où elle en était.
4. **Gravier et sable** : creuse dans une zone avec du gravier, elle attend qu'il tombe et recreuse.
5. **Lave** : avec un seau vide, elle ramasse les sources de lave et s'en sert comme carburant (1000 unités par seau).
6. **Redémarrage** : pendant qu'elle creuse, ouvre-la et maintiens **Ctrl+R** (redémarrage), ou quitte le monde et reviens. Elle doit afficher « Reprise du chantier » et continuer sans se perdre. **Ctrl+T** pendant les 3 secondes annule la reprise.

## 5. Atelier de fours (brique 2)

L'atelier s'active tout seul quand il y a un **coffre à cuire à droite** de la tortue. Sans ce coffre, elle fait exactement comme avant.

À chaque passage à la base (retour de carrière ou fin de chantier), elle :

1. vide ses déchets dans la poubelle, comme avant ;
2. range le **charbon** trouvé dans le **coffre du haut** (elle et les fours s'y servent) ;
3. met ce qui se cuit dans le **coffre à cuire** : fer et or bruts, sable (jusqu'à un plafond), bûches (au-delà des 16 gardées au dépôt) ;
4. s'il manque des fours et qu'elle a au moins 8 cobblestone : équipe l'établi, fabrique les fours, puis les pose à sa gauche (cases 2 à 5). Pendant la fabrication, ses autres objets attendent dans le coffre à cuire ;
5. fait le tour des fours : par **le dessus**, elle remplit l'entrée ; par **un petit tunnel en dessous**, elle récupère les produits et ajoute juste le charbon qu'il faut ;
6. dépose les produits : lingots et verre au dépôt, charbon de bois dans le coffre du haut.

**Commande `pionniere atelier`** : sans carrière, elle fabrique et pose les fours, puis repasse toutes les 30 s jusqu'à ce que tout soit cuit. Pratique pour cuire le sable du kit. Elle s'arrête seule et dit pourquoi (tout est cuit, plus de charbon, pas assez de cobblestone).

### Tester l'atelier en jeu

1. Fais `maj` (ou `maj pionniere claude/project-thread-8d3b82` pour tester la branche avant la fusion).
2. Monte la base : coffre derrière, coffre au-dessus avec du charbon, **coffre à droite**, 6 cases libres à gauche.
3. Donne à la tortue : établi, poubelle, seau, 32 cobblestone, 1 pile de sable, 32 bûches.
4. Lance `pionniere atelier`. Elle doit équiper l'établi (il disparaît de l'inventaire), fabriquer 4 fours, les poser à sa gauche, puis cuire.
5. À vérifier : du verre et 16 charbons de bois à la fin (verre au dépôt, charbon de bois dans le coffre du haut), 16 bûches au dépôt, le seau revenu dans la tortue, aucun coffre cassé.
6. Redémarre-la (Ctrl+R) pendant qu'elle est sous ou sur les fours : elle doit rentrer à la base et continuer.
7. Ensuite, une petite carrière (`pionniere 5 5 9`) : le fer brut doit passer par les fours.

## Réglages

En haut de `pionniere.lua` : listes `JETER` (items jetés), `JETER_MODS` (mods entiers jetés, `mekanism` pour l'instant), `GARDER` (ce qu'elle garde sur elle), `JETER_EN_CHANTIER` (`false` par défaut : avec une poubelle, elle garde ses déchets jusqu'au retour ; `true` : elle les jette au sol en chantier, pour moins d'allers-retours), `CIBLE_CARBURANT`, `MARGE_CARBURANT`.

Atelier : `NB_FOURS` (4), `CUIRE` (ce qui est cuit), `CUIRE_BUCHES` et `BUCHES_A_GARDER` (16), `LIMITE_SABLE` (256 : au-delà, le sable va à la poubelle), `COMBUSTIBLE` (charbon, charbon de bois, bloc de charbon ; en plus, tout item dont le nom contient « coal », comme les blocs de charbon de bois de Mekanism, compte comme combustible et n'est jamais jeté), `ATTENTE_ATELIER` (30 s).

## Limites connues (à régler dans les prochaines briques)

- **Pas de GPS** : la position est comptée pas à pas depuis la base. Un pas interrompu par un arrêt est détecté grâce au carburant, mais si l'arrêt tombe pile pendant un **demi-tour**, l'orientation peut être fausse. Le GPS réglera ça.
- **Chunk** : si tu t'éloignes, le chunk se décharge et la tortue s'arrête ; elle reprend quand tu reviens. La Chunky Turtle d'Advanced Peripherals réglera ça.
- Si le carburant est illimité dans la config du serveur, la détection du pas interrompu ne marche pas.
- **Sans poubelle**, les blocs jetés restent au sol 5 minutes avant de disparaître (délai fixe en vanilla). Pour limiter le lag, la tortue garde ses déchets et ne les jette que quand son inventaire est presque plein, par piles entières : environ 10 fois moins d'items au sol. **Avec la poubelle**, plus rien au sol, mais un peu plus d'allers-retours car les déchets remplissent son inventaire.
- Elle s'arrête proprement si elle rencontre la roche-mère (bedrock), puis rentre à la base.
- Quand elle s'arrête, le message donne la vraie raison (par exemple `creusage refuse : No tool to dig with`).
- Le coffre de dépôt plein la fait attendre (message toutes les 30 s).
- **Atelier** : le cuivre n'est pas cuit (inutile pour l'instant, ajoute `minecraft:raw_copper` dans `CUIRE` si besoin). La tortue fait le plein jusqu'à 5000 dans le coffre du haut, donc elle peut vider le charbon avant les fours : garde-le bien rempli, ou baisse `CIBLE_CARBURANT`. Les fours en cours de cuisson continuent sans elle et elle récupère les produits au passage suivant.
