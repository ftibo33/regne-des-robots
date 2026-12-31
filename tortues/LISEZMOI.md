# Tortue pionnière : carrière (brique 1), atelier de fours (brique 2), récolte de sable (brique 3), ordinateur central (brique 4), usine à tortues (brique 5)

Programme de la tortue : `pionniere.lua` (il crée lui-même `startup.lua`).

## 1. Copier le programme dans la tortue

**Depuis GitHub (le plus simple)** : dans la tortue, tape
`wget run https://raw.githubusercontent.com/ftibo33/regne-des-robots/main/tortues/maj.lua pionniere`
Ensuite, pour récupérer les dernières versions après une fusion, tape juste `maj` (détails dans le README à la racine).

**En dépannage : glisser-déposer.** Télécharge `pionniere.lua`, ouvre la tortue (clic droit) dans Minecraft, puis fais glisser le fichier depuis l'explorateur Windows sur la fenêtre de la tortue. CC:Tweaked le copie tout seul. Tape `ls` pour vérifier qu'il est là.

**Sinon, par les dossiers du monde.** Dans la tortue, tape `id` pour connaître son numéro, puis `label set pionniere` (et crée un fichier bidon avec `edit test` puis Ctrl, Save, pour que le dossier existe). Copie ensuite `pionniere.lua` dans :
`curseforge\minecraft\Instances\<ton profil>\saves\<ton monde>\computercraft\computer\<id>\`

Pense à donner un nom à la tortue (`label set pionniere`) : une tortue nommée garde ses fichiers et son carburant quand on la casse et qu'on la ramasse.

## Kit de départ

La liste, la disposition et le choix du site sont dans [docs/installation.md](../docs/installation.md), sections 3, 5 et 6 (kit réduit du 25 déc.) : un coffre double derrière, 256 Coal au-dessus, un coffre à cuire à droite, et six sortes d'objets (Crafting Table, Ender Pearl, Ender Tendril Seed, Chunk Controller, Sugar Cane, Sheep Spawn Egg).

Pour tester l'atelier ou le central seuls, sans `pionniere base`, donne-lui 64 cobblestone.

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
= 5 blocs de large (vers la droite), 5 de long (devant), 9 de profondeur (sa propre couche comprise). Commence petit pour le test. Autres commandes : `pionniere reprendre`, `pionniere annuler`, `pionniere atelier` (section 5), `pionniere sable` (section 6), `pionniere central` (section 7) et `pionniere tortue` (section 8).

### Minage en galeries (production)

```
pionniere galeries [tunnel [branche [niveau]]]
```
Au lieu d'une carrière qu'on repasse en boucle depuis la surface : un **puits** (la colonne devant la base, la même que celui de la cobblestone) jusqu'à la roche-mère, puis, **5 blocs plus haut** (la roche-mère est mêlée jusqu'à y=-60 ; le niveau est donc loin de la roche-mère, vers y=-58 si la base est vers 65), un **tunnel principal** (`tunnel` blocs, 60 par défaut) avec, **tous les 3 blocs**, une **branche** de `branche` blocs (24 par défaut) à droite puis à gauche. Chaque case est creusée sur 3 de haut ; sur les flancs, elle creuse aussi tout minerai visible (cuivre laissé) au niveau du milieu, puis **suit le filon** : elle entre dans la case, explore les six voisins de proche en proche (au plus 40 cases, à 10 pas de la galerie) et revient par le même chemin. Une **sonde des parois** (4 pas de carburant de plus par case) regarde aussi les flancs du haut et du bas, le plafond et le sol (elle monte puis descend d'un cran dans les cases déjà creusées) ; elle n'a lieu qu'au niveau de l'or, et au fond tant que la pionnière cherche des diamants (décision prise à la base), jamais au niveau haut ni au fond pour la mineuse nomade. Réglage `PAROIS = false` pour la couper. Elle s'arrête si l'inventaire est presque plein ou si le carburant ne couvrirait plus le retour à la base (la nomade garde sa réserve). Le chemin est dans l'état (`etat.filon`) : après un redémarrage en plein détour, elle reprend le filon là où elle en était, puis revient. Les minerais jetés (cuivre, Mekanism) ne sont jamais suivis. Test : `lua tests/test_filon.lua`. Les coffres Ender du kit ne restent plus sur la pionnière : elle les dépose au dépôt, et les y reprend à la naissance de la mineuse (un pour elle, un pour le coffre jumeau) ; si elle les porte encore, ça marche aussi.

Elle ne revient à la base que si l'inventaire est plein ou le carburant bas, fait son passage habituel (dépôt, fours, sable...) puis retourne à l'étape où elle en était (état sur disque, reprise après redémarrage comme avant). Elle ne circule que par des cases déjà creusées (puits, tunnel, branche) et ne touche jamais à la surface. Une branche bloquée (roche-mère, obstacle) est abandonnée, les autres continuent. `niveau` (y relatif à la base, -3 ou moins) fixe le niveau à la main : `pionniere galeries 12 6 -20` pour un test rapide. Test : `lua tests/test_galeries.lua`.

### Tout d'une commande : `pionniere base`

```
pionniere base
```

À taper une seule fois, sur une base neuve (kit, coffres de dépôt, carburant et à cuire en place). Enchaînement, repris tel quel après un redémarrage (état sur disque, plus les fichiers `usine` et `base_central` pour ce qui est déjà fabriqué) :

1. Passages à la base répétés jusqu'à l'ordinateur central posé avec son modem : atelier (établi, 4 fours), sable, verre. Sans four ni cobblestone, elle mine d'abord de quoi faire les fours (puits devant la base), puis la stone du central.
2. Puis galeries **sans fin**, dans **quatre directions** à partir du même puits (voir « Quatre bras » plus bas). Un échec (carburant, obstacle sur le tunnel) la fait rentrer, passer à la base, attendre 10 minutes et réessayer, sans effacer l'état.

**Trois réseaux de galeries.** Le réseau *profond* (fond du puits + 5, diamants, redstone) ne trouve presque ni fer ni charbon. Elle en creuse donc un second, *haut*, à `niveau profond + K.ECART_HAUT` (81 : y = -57 devient y = 24 ; iron triangulaire de -24 à 56 avec un pic à 16, un peu de charbon qui n'existe pas du tout sous y = 0 ; 24 plutôt que 16 car le charbon y est un peu moins rare). Pas de GPS : le niveau haut se déduit du niveau profond, et le puits le traverse déjà. Les champs `niveau`, `tunnel` et `etape` de l'état sont ceux du réseau actif ; les autres sont rangés dans `etat.ranges`, par nom (un ancien `etat.autre` est converti ; un ancien état sans `reseau` est lu comme « profond »). Le choix se fait à chaque passage à la base (`K.choisirReseau`, le dépôt est à portée) : **haut** tant que le fer du dépôt (lingots + brut + coffre à cuire) est sous 7 par tortue à fabriquer, ou que le charbon (carburant, dépôt, inventaire) est sous 64 alors que la bûcheronne n'existe pas ; puis, fer et charbon acquis, **or** (une fois les tortues de base faites, il passe même avant la réserve de fer) (`K.ECART_OR` = 41 : y = -57 devient y = -16, pic de l'or) tant que le GPS n'est pas fini et que l'or du dépôt (lingots + brut) est sous `K.orVoulu()` (8 par hôte restant, +8 pour le modem Ender du central s'il manque) ; sinon **profond**. Une fois la bûcheronne et la fermière fabriquées, elle garde une **réserve de fer** : sous `K.FER_RESERVE` (32 lingots, bruts et coffre à cuire compris) elle remonte au réseau haut, et y reste jusqu'à `K.FER_RESERVE_ARRET` (64) pour ne pas faire la navette. Pas de changement avant `K.ETAPES_MIN` (150) étapes dans un réseau. Quand seul le charbon manque (rare en haut), elle alterne par tranches de `K.ETAPES_ALTERNE` (600) étapes pour ne pas oublier le fond. Le niveau de l'or alterne aussi par tranches de `K.ETAPES_ALTERNE` si l'or tarde. Le central affiche `minage haut`, `minage profond` ou `minage or`. Test : `lua tests/test_deux_niveaux.lua`.

**Quatre bras.** Dans chaque réseau (profond ou haut), les galeries partent du puits dans quatre directions (`etat.bras` : 1 = avant +z, 2 = droite +x, 3 = arrière -z, 4 = gauche -x), les troncs formant une croix : x = 0 pour les bras avant et arrière, z = 1 pour les bras droite et gauche. Les bras 2 à 4 commencent par un **tronc nu** de `branche + 3` blocs arrondis au multiple de 3 (27 par défaut, `K.decalage`) sans branches, de sorte que les branches de deux bras voisins ne se croisent jamais (le bras avant, lui, garde sa géométrie d'avant : ses branches sont dans |x| ≤ 24, z ≥ 4). Un bras est fini quand son tunnel atteint `K.LIMITE_BRAS` (120) blocs ; elle passe alors au suivant (`K.prochainBras`, journal « Bras avant termine : je passe au bras droite »). **Quand les quatre sont finis**, nouveau tour : chaque bras est rallongé de `K.RALLONGE_BRAS` (60) blocs et reprend à l'étape où il s'était arrêté (`etat.fait[bras]` = longueur déjà minée ; `etat.tour`) : la croix grandit donc régulièrement, et plus elle grandit plus les trajets coûtent en carburant (voir plus bas la réserve). Le bras arrière passe sous la base (l'ancienne ferme des perles descendait jusqu'à y = -14) : il est sauté si le niveau est plus haut que `K.NIVEAU_MAX_ARRIERE` (-16). Un ancien état (un seul tunnel vers l'avant) devient le bras 1 : ses noeuds finis comptent, et s'il dépasse déjà 120 blocs elle change de direction aussitôt (sans reset, après un `maj`). Le trajet suit toujours les troncs (`K.cheminPlat`, via le centre pour changer de bras). Test : `lua tests/test_quatre_bras.lua`.

**Départ avec réserve de carburant.** Avant de repartir en galeries, elle exige l'aller-retour jusqu'à la prochaine étape plus `K.RESERVE_MINAGE` (300) de carburant pour miner (`K.pleinAvantDepart`). Sinon elle attend à la base, prête à repartir, et le dit dans le journal (« Carburant N : il m'en faut M pour repartir (aller-retour X + réserve de minage Y). J'attends le charbon de bois a la base ») ; toutes les 60 s elle regarde si du charbon est arrivé dans le coffre du haut, et toutes les 5 minutes elle fait son passage à la base (fours, atelier, usine) pour que le charbon de bois se refasse.

**Amorçage du charbon de bois.** Quand le carburant est sous le besoin et que le coffre du haut est vide, `K.amorcer` prend des bûches au dépôt (8 au plus par passage), en brûle juste assez pour atteindre 60 de carburant (le trajet dans l'atelier), garde 2 bûches comme combustible du four et cuit le reste en charbon de bois, qui arrive au coffre du haut. **Réserve** : tant que la bûcheronne ou la fermière restent à fabriquer, 3 bûches d'une même sorte par tortue (`K.BUCHES_PAR_TORTUE` : coffre + bâtons de la pioche) ne sont jamais prises, sur la sorte la plus abondante. S'il ne reste que cette réserve, ou si elle ne porte que `K.AMORCE_RESERVE` bûches (2) ou moins, elle ne brûle rien, ne repart pas en tournée à vide (c'était une boucle sans fin : les bûches retournaient au coffre à cuire, étaient reprises, etc.) et le journal dit : « trop peu de buches pour faire du charbon de bois (N sur moi, G gardees pour fabriquer la bucheronne et la fermiere). Mets du charbon dans le coffre du haut (ou des buches en plus au depot) ».

**Journal sur disque.** Chaque message de la pionnière est aussi écrit dans le fichier `journal` (heure réelle, jour du jeu, position). `pionniere journal [n]` affiche les n dernières lignes (20 par défaut) ; `edit journal` et `edit journal.old` donnent tout. Le fichier est borné : au-delà de 24 000 octets il devient `journal.old` (l'ancien est écrasé). Un message identique répété n'est écrit qu'à sa 1re, 2e, 10e, 100e... fois, avec « (repete N fois) ». Le journal n'est ni effacé par `annuler` ni touché par `maj`.

**Jalons.** Les grandes étapes (début de la base, atelier, central, naissance de chaque tortue, GPS, machines Mekanism, premier Steel Dust, Linking Tool, Ender Chests, Sugar Cane, première récolte de perles, premier arbre coupé, kit de colonie complet...) sont aussi notées dans un fichier à part, `jalons`, une ligne datée la première fois seulement : `2026-12-25 09:10 j12 GPS en place (4 hotes)`. Il n'a pas de rotation, donc rien ne s'y perd, et il reste petit puisque chaque étape n'y entre qu'une fois. Chaque tortue écrit le sien sur son propre disque (jamais sur la disquette du central). `pionniere jalons`, `bucheronne jalons` et `fermiere jalons` l'affichent ; `outils/journaux.sh` (choix 5) réunit ceux de toutes les tortues, dans l'ordre, depuis le terminal du PC et sans arrêter personne, avec le nom de chacune (`bucheronne2` ; nom recopié par `radio.lua` dans le fichier `nom`). Quand un rôle a plusieurs tortues, les choix 1 à 4 et 6 demandent laquelle. À chaque question, on peut ajouter après le numéro `-30` (les 30 dernières lignes) ou `-r drawer` (recherche, majuscules ou non), ou les deux (`1 -r drawer -30`) ; `journal.old` est alors lu aussi. Ajouter une étape : `K.jalon("Texte fixe", "détail variable")` (`jalon(...)` chez les deux autres), sans parenthèse dans le texte fixe. Une partie commencée avant cette version n'a pas ses étapes passées : une étape qui se reproduit y est notée à sa prochaine occurrence. Test : `lua tests/test_jalons.lua`.

**Choix du réseau.** Tant qu'il reste une tortue de base à fabriquer et que le fer manque, elle reste au fond jusqu'à avoir 3 diamants (ou une pioche en diamant au dépôt), puis monte aussitôt au réseau haut, sans attendre `K.ETAPES_MIN`.

**Journal de la bûcheronne et de la fermière.** Elles écrivent aussi leurs messages dans le fichier `journal` (code dans `radio.lua`, donc installé avec `maj`), avec les mêmes règles que la pionnière : heure réelle, jour du jeu, position ; bornées à 24 000 octets puis `journal.old` ; un message répété n'est écrit qu'à sa 1re, 2e, 10e, 100e... fois. `bucheronne journal [n]` et `fermiere journal [n]` affichent les n dernières lignes.

**Signe de vie pendant l'attente.** La fermière dort 30 min et la bûcheronne 15 min entre deux tournées : le central les aurait déclarées muettes (`SILENCE_MAX` = 15 min). Elles dorment maintenant par tranches de 60 s (`radio.dormir`) et renvoient leur état (au plus toutes les 30 s, toutes les 5 min avec une Chunky Turtle) : rien au journal, aucun déplacement, aucun carburant. `SILENCE_MAX` reste à 15 min : une vraie panne reste visible.

**Modem de la tortue neuve.** Avant de partir au berceau, la pionnière reprend un modem sans fil du dépôt (par exemple le modem normal qu'un modem Ender a remplacé), sinon en fabrique un (8 stone + 1 perle, `K.modemPourTortue`) et le donne à la tortue avec son charbon : le central la voit alors dans son registre. Sans perle, sans stone ou sans modem, rien ne bloque : la tortue naît sans modem et le journal le dit. Elle équipe le modem au démarrage (`radio.equiper`).

**Tortue de l'usine.** Le charbon de la tortue neuve (`K.CHARBON_TORTUE`, 16) est exigé avant de la poser : sinon « pas assez de charbon pour la tortue neuve ». Si la pose a échoué et que la tortue a été rangée au dépôt alors que l'usine la croit posée, elle la reprend. La raison d'échec (`etat.raisonUsine`) est la vraie cause, et non plus « retour du berceau impossible » seul.

**Modem Ender du central.** Dans CC:Tweaked (`WirelessNetwork.tryTransmit`, 1.21.x) un message passe à toute distance, dans la même dimension, si l'émetteur **ou** le récepteur est un modem Ender : un seul sur le central suffit, la pionnière garde son modem normal. Quand le dépôt a 8 lingots d'or et 1 œil de l'Ender (ou, à défaut, 1 poudre de blaze au-delà de la réserve et 1 perle : elle fabrique l'œil), `K.modemEnder` fabrique le modem Ender (8 or autour d'un œil), reprend le modem normal du central et pose l'Ender à sa place (`c.ender` dans `base_central`). Il n'y a rien à attendre : sans or ni œil, le central garde son modem normal et la raison est notée au journal. Désactivable : `CENTRAL_ENDER = false`.
3. À chaque passage à la base, après le central : bûcheronne (charbon de bois renouvelable), puis fermière (`K.usineBase`, une tortue par passage, rôle noté dans `usine`). Il faut au dépôt 7 fer, 3 diamants et 1 redstone par tortue (la mine les apporte) ; la dotation du rôle (graines, pousses, terre) vient du dépôt. Tant que le berceau est occupé ou qu'il manque quelque chose, le message est écrit une fois et on réessaie au passage suivant.

**Vérification du kit (`K.bilanKit`, `K.verifierKit`).** Au premier départ seulement (`K.premierDepart` : ni `base_central`, ni `sabliere`, ni `usine`), elle compare son inventaire et ses coffres à docs/installation.md. Indispensable (elle attend, revérifie toutes les `K.ATTENTE_KIT` = 10 s) : coffre de dépôt derrière, coffre carburant au-dessus, 64 Coal, Crafting Table, 1 Ender Pearl, 3 Sugar Cane (ou du papier, ou un Floppy Disk). Facultatif (avertissement) : le reste. `etat.kitAVerifier` fait refaire la vérification par `pionniere reprendre` si on a quitté pendant l'attente ; `pionniere base tant-pis` n'attend pas. Test : `lua tests/test_kit.lua`.

**Nouveau départ (`K.NOUVEAU_DEPART`, 25 déc.).** `pionniere base` sur une base neuve pose `etat.surface` : c'est lui qui active tout ce qui suit (`K.nouveau()`). Une partie commencée avant ne l'a pas et garde l'ancienne séquence. Une copie est dans le fichier `depart`.
- **Surface** : `K.recolterArbres` fait le tour du site par anneaux (6, 11, 16, 21 blocs), coupe les arbres, cueille des Oak Sapling et creuse la Dirt au pied des troncs (24 bûches, 12 pousses, 32 Dirt). Le dépôt garde 32 Dirt ; la bûcheronne en reçoit 16 au plus, il en reste pour l'argile du Crucible. S'il en manque alors, `K.chercherTerre` ressort en creuser. Puis sable, cannes, fours, `K.fabriquerPoubelle`.
- **Descente avant le central** : elle part miner dès que la surface est finie (`etat.surface.fini`) ; `K.fabriquerDisquette` et `K.fabriquerSeau` attendent la redstone et le fer.
- **Ordre des étapes suivantes** : `K.ETAPES` (machines, Drawers, GPS, Geo Scanner) puis Crucible, Ender Chests et mineuse. `K.attendreTour(nom)` retient une étape tant que les précédentes ne sont pas finies, pendant `K.PATIENCE` (12) passages au plus. `K.premierBesoin` cuit d'abord ce dont l'étape en cours a besoin.
- **Drawers** (`K.passerAuxDrawers`) : le coffre double est vidé dans deux coffres de passage en (0, 0, 1) et (0, 0, 2), puis remplacé par le Storage Controller. Phases notées dans `etat.surface.drawers` (tampon, vider, echange, moitie, relier, remplir, demonter, fini), reprises après un redémarrage.
- **Dépôt plein avant les Drawers** : `K.deborder` jette le surplus d'un objet qui a déjà 4 piles, au lieu d'attendre sans fin.
- **Charbon** : sous 300 de carburant (`K.ETAPES_CARBURANT`), elle ne pose ni ne fabrique rien, et garde ses pas pour les fours. Quand la mineuse n'attend plus que son charbon, elle reste à la base (6 h au plus) au lieu de le brûler en trajets.

Test : `lua tests/test_nouveau_depart.lua` (kit exact, arrêts en plein passage aux Drawers).

Test : `lua tests/test_base.lua`. À prévoir plus tard : une tortue d'atelier dédiée (le code de passage à la base, `passageBase`, reste séparé du minage), et un minage qui change de direction ou de niveau pour limiter la distance au retour.

### Chunky Turtle (pionnière)

Avec un contrôleur de chunks (Advanced Peripherals) équipé à côté de la pioche, aucun côté n'est libre. `radio.lua` gère alors le modem : il reste dans l'inventaire (gardé par `GARDER`), et toutes les 5 minutes (`INTERVALLE_CHUNKY`) la tortue l'échange contre le contrôleur, envoie son état, puis remet le contrôleur (`R.restaurer`). Pour fabriquer, l'établi prend la place du contrôleur, qui revient ensuite (`remettreModem`). Le central considère une tortue muette après 15 minutes (`SILENCE_MAX`). Sans contrôleur, comportement inchangé. La base est chargée par `/forceload` (docs/installation.md, section 4). Test : `lua tests/test_radio.lua` (cas 7).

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
3. met ce qui se cuit dans le **coffre à cuire** : fer et or bruts (y compris ceux posés dans le coffre de dépôt par toi ou une autre tortue : elle les y reprend), sable (jusqu'à un plafond), bûches (au-delà des 16 gardées au dépôt) ;
4. s'il manque des fours et qu'elle a au moins 8 cobblestone : équipe l'établi, fabrique les fours, puis les pose à sa gauche (cases 2 à 5). Pendant la fabrication, ses autres objets attendent dans le coffre à cuire ;
5. fait le tour des fours : par **le dessus**, elle remplit l'entrée ; par **un petit tunnel en dessous**, elle récupère les produits et ajoute juste le charbon qu'il faut ;
6. dépose les produits : lingots et verre au dépôt, charbon de bois dans le coffre du haut.

**Commande `pionniere atelier`** : sans carrière, elle fabrique et pose les fours, puis repasse toutes les 30 s jusqu'à ce que tout soit cuit. Pratique pour cuire le sable du kit. Elle s'arrête seule et dit pourquoi (tout est cuit, plus de charbon, pas assez de cobblestone).

**Fin de carrière avec atelier** : quand la carrière est finie, la tortue ne s'arrête plus tout de suite. Elle repasse aux fours toutes les 30 s jusqu'à ce que tout soit cuit, range le verre et les lingots dans le coffre de dépôt, puis affiche « Tout est cuit » et « Chantier termine ». Sans ça, le dernier verre restait dans les fours.

### Tester l'atelier en jeu

1. Fais `maj` (ou `maj pionniere claude/project-thread-8d3b82` pour tester la branche avant la fusion).
2. Monte la base : coffre derrière, coffre au-dessus avec du charbon, **coffre à droite**, 6 cases libres à gauche.
3. Donne à la tortue : établi, poubelle, seau, 32 cobblestone, 1 pile de sable, 32 bûches.
4. Lance `pionniere atelier`. Elle doit équiper l'établi (il disparaît de l'inventaire), fabriquer 4 fours, les poser à sa gauche, puis cuire.
5. À vérifier : du verre et 16 charbons de bois à la fin (verre au dépôt, charbon de bois dans le coffre du haut), 16 bûches au dépôt, le seau revenu dans la tortue, aucun coffre cassé.
6. Redémarre-la (Ctrl+R) pendant qu'elle est sous ou sur les fours : elle doit rentrer à la base et continuer.
7. Ensuite, une petite carrière (`pionniere 5 5 9`) : le fer brut doit passer par les fours.

## 6. Récolte de sable (brique 3)

Quand le stock de **sable + verre** (coffre de dépôt + coffre à cuire) descend **sous 192**, la tortue part en chercher autour de la base jusqu'à **256** (4 piles), puis le dépose comme d'habitude (il passe ensuite dans les fours s'il y a l'atelier). Elle le fait à chaque passage à la base : entre deux allers-retours de carrière, en fin de chantier, et pendant `pionniere atelier`. Compter le verre évite qu'elle transforme toute la plage en verre.

Comment elle s'y prend :

1. Elle sort **par l'avant** de la base et monte d'un cran : elle voyage sur la couche **juste au-dessus des coffres** (y = 1). Ce qui gêne sur cette couche (tronc d'arbre, butte) est creusé : les bûches sont gardées, la terre va à la poubelle.
2. Elle visite les colonnes **en spirale** autour de la base, les plus proches d'abord, jusqu'à **24 blocs** de distance (carré de 49 × 49 autour d'elle, dans les 4 directions).
3. Dans chaque colonne, elle descend dans l'air ou l'herbe haute jusqu'au sol (3 blocs au plus). Si le sol est du **sable**, elle en creuse **3 blocs au plus**, puis remonte. Sinon (herbe, terre, feuilles, tronc), elle passe à la suivante.
4. **Jamais dans la base** : ni sous les coffres, la poubelle, les fours ou le passage, avec une case de marge tout autour (de 6 cases à gauche à 2 cases à droite, et de 2 cases derrière à 1 case devant).
5. **Jamais dans l'eau** : une colonne avec de l'eau au-dessus du sable est sautée, donc le lit de la rivière n'est pas touché. **Ni à côté de l'eau** : après chaque bloc creusé, elle descend dans le trou (l'eau ne peut pas y entrer tant qu'elle y est) et regarde ses 4 côtés. S'il y a de l'eau, elle remonte, rebouche aussitôt avec le sable repris, et note la colonne pour ne plus y revenir. La rivière ne s'étend donc plus dans les trous.
6. Elle rentre quand elle a assez de sable, quand son inventaire est presque plein ou quand le carburant juste nécessaire au retour est atteint. Avant chaque sortie, elle fait le plein jusqu'à 1000 seulement (le reste du charbon est pour les fours). Si elle est rentrée faute de carburant ou de place, elle vide, refait le plein et **repart d'elle-même**, tant qu'il reste des colonnes à voir.
7. **Retour sans GPS** : elle compte ses pas, revient par la couche y = 1, redescend devant la base et **vérifie que le coffre de dépôt est bien derrière elle**. S'il n'y est pas, elle s'arrête et affiche « je suis perdue » plutôt que de creuser au hasard. Ramène-la alors à la base, face à la carrière, et tape `pionniere reprendre`.
8. Les colonnes **sans sable**, et celles creusées jusqu'au bout de sa portée, sont notées dans le fichier `sabliere` de la tortue et sautées ensuite : quand la plage est épuisée, elle ne fait plus de tournée inutile. Une colonne où il reste du sable à portée est revisitée.

**Commande `pionniere sable`** : récolte tout de suite jusqu'à **256 sables** (ici, le verre ne compte pas), sans attendre que le stock baisse. Elle saute les colonnes déjà notées sans sable (fichier `sabliere`, conservé par `maj`). **`pionniere sable oublier`** efface cette liste et revisite tout : utile si tu as ajouté du sable autour ou déplacé la base. Si elle ne sort pas, elle dit pourquoi, avec les chiffres : sable et verre trouvés dans chaque coffre, ou carburant actuel et carburant nécessaire.

Elle laisse des trous de 3 blocs dans la plage, jamais collés à l'eau. Les fleurs et herbes ramassées en descendant vont à la poubelle ; les pousses d'arbre sont gardées. Les pommes et graines de blé vont aussi à la poubelle (jamais les graines Ender Tendril).

**Plafond de verre** : elle ne cuit le sable que tant que le dépôt a moins de **128 verres** (`LIMITE_VERRE`, sable en cuisson compris). Au-delà, le sable reste en sable au dépôt. Si du sable attend déjà dans le coffre à cuire alors que le plafond est atteint, elle le reprend au passage suivant et le range au dépôt (le reste du coffre à cuire y retourne).

**Ménage du dépôt** (à chaque `deposer()` de la pionnière, donc à chaque passage à la base) : `K.regrouperDepot` fusionne les piles incomplètes d'un même item *dans* le coffre (`pushItems` du coffre vers lui-même, comme `prendreDuDepot`) : rien ne passe par la tortue, un redémarrage ne perd rien. `K.plafonnerDepot` ramène au plafond `K.PLAFOND_DEPOT` : terre 64, lapis 64, pommes 0, graines de blé 0 (surplus à la poubelle ; les graines Ender Tendril ne sont jamais touchées, noms exacts). `K.bruleBatons` (avant `deposer()` dans `passageBase`) reprend les bâtons au-delà de `K.BATON_GARDES` (8, pour les pioches des tortues neuves) et les brûle dans la tortue (5 de carburant chacun) tant que son réservoir a de la place. Les Tendril Pearl (nom différent des Ender Pearls) sont des items à part : deux piles. Test : `lua tests/test_depot.lua`.

**Plafond de redstone (25 déc., demande de Frank)** : 512 (`K.PLAFOND_TOUJOURS`), purges suspendues ou non, mais seulement une fois `K.LIMITE_POUDRE` (128) Blaze Powder au dépôt. `K.redstoneSuffit` tient `etat.redstonePleine` (reprise sous `K.REDSTONE_REPRISE`, 384), que `K.estMinerai` lit. La mineuse l'apprend par 3 cobblestones de plus dans le coffre jumeau. Tests : test_depot 2d et 2e, test_filon 1a, test_releve, test_nomade 7b.

**Purges suspendues (23 déc., décision de Frank)** : `PURGES = false` (haut de `pionniere.lua`). Terre, lapis, bâtons, surplus de sable et de quartz/fragments restent au dépôt ; le regroupement des piles continue, les pommes et graines de blé sont toujours jetées (`K.PLAFOND_TOUJOURS`), et les plafonds de sable (récolte) et de verre (cuisson) limitent toujours la production. Garde-fou : quand le dépôt n'a plus que `K.DEPOT_CASES_MIN` (4) cases libres, les purges reprennent d'office (message dans le journal), car un dépôt plein bloque toutes les tortues. `PURGES = true` les rend définitivement.

**Redstone du Geo Scanner : le fond d'abord (23 déc., décision de Frank).** Tant que la gardienne attend de fabriquer le scanner et que la redstone (blocs comptés 9) est sous `K.reserveRedstone()` (46), `K.reseauVoulu` renvoie « profond / redstone », avant l'or du GPS ; la redstone ne se trouve qu'au fond. Le service du Metallurgic Infuser protège aussi cette réserve (`K.reserveRedstone()` au lieu de la réserve fixe de 16). Tests : tests/test_releve.lua.

**Redstone avant poudre de blaze** : un bloc de redstone n'est fait que si, après conversion, il reste au moins `K.RATIO_REDSTONE` (2) fois plus de redstone que de poudre (blocs en route compris) et au moins `K.PLANCHER_REDSTONE` (64). `K.RESERVE_REDSTONE` (16) ne change pas : le Geo Scanner n'exige pas plus de redstone qu'avant.

**Poudre de blaze** (mod Enriching Blaze Powder, bloc de redstone cuit = 1 poudre) : à chaque passage à la base, avec l'atelier, la tortue met en blocs (à l'établi, 9 → 1) la redstone du dépôt **au-delà de 16 redstone gardées** (`K.RESERVE_REDSTONE`, pour les ordinateurs et lecteurs), jusqu'à 7 blocs par fabrication. Les blocs vont aux fours comme le reste et la poudre revient au dépôt. Elle vise **128 poudres** (`K.LIMITE_POUDRE`, blocs en route compris) et ne fabrique rien tant que les fours cuisent. Les yeux de l'Ender (modem Ender du central, plus tard les hôtes GPS) puisent dans cette poudre dès la première. À vérifier en jeu : dépose 200 redstone au dépôt, lance `pionniere atelier`, il doit rester 16 redstone et apparaître des poudres de blaze.

**Quartz de l'Overworld** (mod Sky's Overworld Quartz) : la tortue garde les fragments trouvés en minant. À chaque passage à la base, avec l'atelier, elle assemble **4 fragments → 1 quartz** (2×2 à l'établi) tant que le dépôt a moins de **64 quartz** (`K.LIMITE_QUARTZ`, fragments comptés pour un quart). Au-delà, quartz et fragments en trop vont à la poubelle. Identifiant vérifié dans le jar du mod (1.2) : `overworldquartzore:quartz_fragment`, recette sans forme 4 fragments → 1 quartz (par prudence, `K.estFragment` reconnaît aussi tout item hors Minecraft contenant « quartz » et « fragment »). Sans le mod, rien ne se déclenche. À vérifier en jeu : que la recette passe à l'établi de la tortue.

### Tester la récolte de sable en jeu

1. Fusionne la PR, puis tape `maj` dans la tortue.
2. Place la base **à quelques blocs de ta plage** (moins de 24 blocs), comme d'habitude : coffre derrière, coffre au-dessus avec du charbon, coffre à cuire à droite, poubelle dessous.
3. Vide le sable et le verre des coffres (ou garde-en moins de 4 piles en tout).
4. Tape `pionniere sable`. Elle doit sortir par l'avant, monter d'un cran, aller vers la plage, creuser des colonnes de sable et revenir.
5. À vérifier : 4 piles de sable + verre au total dans les coffres, aucun coffre, four ni poubelle cassé, rien creusé dans l'eau, la tortue revenue à sa place et tournée vers la carrière.
6. Relance-la et maintiens **Ctrl+R** pendant qu'elle est sur la plage : elle doit rentrer à la base, puis reprendre la récolte.
7. Ensuite, vide le sable des coffres et lance une petite carrière (`pionniere 5 5 9`) : au premier retour à la base, elle doit partir chercher du sable avant de retourner creuser.

## 7. Ordinateur central (brique 4)

Vue de côté (la carrière est à droite du schéma) :

```
 y=1     ·        ·       ·              <- la tortue passe ici
 y=0  [lecteur] [ORDI] [dépôt] [TORTUE] → carrière
```

L'ordinateur central se pose **au sol, juste derrière le coffre de dépôt**, et son **lecteur de disquette juste derrière lui**. La tortue y va par le couloir des fours (la case libre à sa gauche), monte d'un cran et passe au-dessus. Ces deux cases sont protégées (jamais creusées) et la récolte de sable ne touche pas à la zone.

**Ce qu'il faut** : 14 *stone*, 1 vitre, 3 redstone et 1 disquette, dans la tortue ou dans le coffre de dépôt (elle va les y chercher, même au fond du coffre).

- La **stone** : elle cuit sa cobblestone dans les fours (après le reste, dans un four libre) tant que le dépôt a moins de **32 stone** (`PIERRE_VOULUE`). Elle garde toujours 8 cobblestone par four qui reste à fabriquer. **Si elle n'a plus de cobblestone**, elle va en miner : elle creuse un puits juste devant la base (la première case de la carrière) et prend la stone autour de lui, jusqu'à une pile, 48 blocs de profondeur (`PUITS_MAX`) ou la roche-mère. Le puits reste ouvert et resservira.
- La **vitre** : elle fabrique 16 vitres avec 6 verres (les 15 en trop vont au dépôt).
- La **redstone** et la **disquette** : dans le kit. Si tu les mets dans la tortue, elle les range au dépôt au premier passage (comme le verre), puis les y reprend au moment de fabriquer : c'est normal.

**Comment ça se passe**, à un passage à la base, quand tout est là :

1. elle fabrique les vitres, le lecteur de disquette et l'ordinateur avec son établi (comme pour les fours, ses autres objets attendent dans le coffre à cuire) ;
2. elle pose le lecteur, y met la disquette et y écrit trois fichiers : `central.lua` (elle le porte sur elle, `maj` le lui installe), `maj.lua` et un `startup.lua` ;
3. elle pose l'ordinateur et l'allume ;
4. au démarrage, l'ordinateur lit la disquette : il se nomme `central`, retient son rôle (`central`), copie ses programmes et lance `central`. Il le refera à chaque démarrage ;
5. elle note dans son fichier `base_central` que c'est fait, et n'y revient plus.

**Commande `pionniere central`** : fait tout ça tout de suite (fours compris s'il le faut), et attend la cuisson de la stone et du verre en repassant toutes les 30 s. Elle s'arrête seule et dit pourquoi (central posé, redstone ou disquette manquante, pas de stone à miner, plus de charbon). En carrière, elle le fait toute seule à un retour à la base dès que tout est prêt.

**Ce que fait le central pour l'instant** : il affiche l'état de la base et tient le **registre des tortues** (qui est là, où, depuis quand elle n'a rien dit ; une tortue muette depuis 5 minutes est marquée `MUETTE`). Le registre a besoin d'un **modem sans fil** : la tortue le fabrique (8 stone + 1 perle de l'Ender) juste après avoir posé l'ordinateur, dans la même sortie si elle a la perle, et le pose contre **le côté gauche de l'ordinateur** (vu depuis la tortue à la base), en passant par le sol à côté de lui. Pas sur le dessus : la couche juste au-dessus des coffres sert de passage. L'ordinateur le détecte tout seul et ouvre rednet. Sans perle, elle pose quand même l'ordinateur et dit qu'il manque la perle ; quand tu en mets une dans la tortue ou le dépôt, `pionniere central` (ou un simple retour à la base) pose le modem. Les tortues ne lui parlent pas encore : ça viendra avec leurs propres modems.

**Mettre à jour le central** : sur l'ordinateur, tape `maj` (il a retenu son rôle). Pour le refaire de zéro, casse l'ordinateur et le lecteur, puis dans la tortue `delete base_central`.

### Tester le central en jeu

1. Fusionne la PR, puis tape `maj` dans la tortue (elle reçoit `central.lua` en plus).
2. Base comme d'habitude, avec l'atelier, et **2 cases libres derrière le coffre de dépôt**.
3. Mets dans la tortue ou le coffre de dépôt : 4 redstone, 1 disquette, au moins 6 verres (ou du sable). Pas besoin de cobblestone : sans elle, elle va en miner devant la base.
4. Tape `pionniere central`. Elle cuit la stone (quelques minutes), fabrique, part par la gauche, pose le lecteur puis l'ordinateur derrière le dépôt et revient.
5. À vérifier : l'ordinateur allumé affiche « Ordinateur central », il s'appelle `central`, puis `central1` une fois que la pionnière lui a parlé (`label get`), `ls` montre `central.lua`, `maj.lua`, `startup.lua`, `role` ; la disquette est dans le lecteur ; aucun coffre cassé ; la tortue revenue face à la carrière.
6. Redémarre l'ordinateur (Ctrl+R) : il doit relancer `central` tout seul.
7. Redémarre la tortue (Ctrl+R) pendant qu'elle est derrière la base : elle doit rentrer et finir.

### Tester le modem du central en jeu

1. Fusionne la PR, puis `maj` dans la tortue.
2. Mets **1 perle de l'Ender** dans la tortue (ou le dépôt). Pour la stone, rien à faire : elle en cuit ou en mine.
3. Tape `pionniere central`. Si l'ordinateur est déjà posé, elle ne refait que le modem : fabrication, sortie par la gauche, passage derrière la base, descente sur le sol à gauche de l'ordinateur, pose du modem, retour.
4. À vérifier : le modem est collé au côté de l'ordinateur (pas posé par terre) ; l'écran du central passe à « Modem : … (rednet ouvert) » sans redémarrer ; aucun coffre cassé ; la tortue revenue face à la carrière.
5. Sur l'ordinateur, `peripheral.getNames()` dans `lua` doit lister le côté du modem.

## 8. Usine à tortues (brique 5)

**Commande `pionniere tortue`** (ou `pionniere tortue <rôle>`, `fermiere` par défaut) : elle fabrique une **Mining Turtle** et la pose dans le **berceau**, au sol juste derrière le lecteur de disquette du central :

```
 z =  0   [TORTUE]               la base
 z = -1   [coffre de dépôt]
 z = -2   [ordinateur central] [modem à gauche]
 z = -3   [lecteur de disquette]
 z = -4   [berceau]              la tortue neuve
```

Il faut d'abord le central et son lecteur (`pionniere central`). Ce qu'elle utilise, pris au dépôt ou sur elle :

| Pièce | Recette | Ce qu'il faut |
|---|---|---|
| Ordinateur | comme le central | 7 stone (cobblestone cuite), 1 redstone, 1 vitre (il en reste 15 du central) |
| Coffre | 8 planches | 2 bûches d'une même sorte |
| Pioche en diamant | 3 diamants + 2 bâtons | 3 diamants, 1 bûche |
| Tortue | 7 lingots de fer + ordinateur + coffre | 7 lingots de fer (minerai de fer cuit par l'atelier) |
| Mining Turtle | tortue + pioche côte à côte | |
| Carburant | | 16 charbons pris dans le coffre du haut, donnés à la tortue neuve |

Un coffre, une pioche en diamant, un ordinateur, des planches ou des bâtons déjà au dépôt servent tels quels. S'il manque du fer, des diamants, de la redstone ou des bûches, elle le dit et s'arrête ; s'il ne manque que de la stone ou du verre, elle attend la cuisson (passage toutes les 30 s), comme pour le central.

**Ce qui se passe ensuite :**

1. elle fabrique les pièces une à une, puis la Mining Turtle ;
2. elle part par le couloir des fours, passe au-dessus du lecteur et **réécrit la disquette** : en plus du central, elle y met `fermiere.lua` (elle le porte, `maj` le lui installe) et le rôle à donner (`role_tortue`) ;
3. elle avance au-dessus du berceau, pose la tortue en dessous, lui donne 16 charbons et sa **dotation** (pour une fermière : toutes les graines d'Ender Tendril du dépôt), puis l'allume ;
4. au démarrage, la tortue neuve lit la disquette : elle retient son rôle (`fermiere`), copie `fermiere.lua` et `maj.lua`, écrit son `startup.lua`, se nomme `fermiere1` (son rôle et le numéro de la base), brûle son charbon, puis lance `fermiere` ;
5. la pionnière revient à la base et note la tortue dans son fichier `usine`.

Si le berceau est déjà occupé (la tortue précédente n'est pas partie), elle range la Mining Turtle au dépôt et le dit ; elle la reprendra au lancement suivant sans en refabriquer une.

Ensuite, la fermière part toute seule cultiver ses perles (section 10).

La même disquette sert à tout le monde : l'ordinateur central démarre toujours en central, une tortue neuve reçoit son rôle, et une tortue qui a déjà un rôle (la pionnière qui redémarrerait au-dessus du lecteur, par exemple) lance simplement son propre `startup.lua`.

### Tester l'usine en jeu

1. Fusionne la PR, puis tape `maj` dans la pionnière (elle reçoit `fermiere.lua` en plus).
2. Central et lecteur déjà posés. Mets dans le coffre de dépôt : **7 lingots de fer** et **3 diamants** (`/give @s minecraft:iron_ingot 7` et `/give @s minecraft:diamond 3`). Vérifie qu'il reste au moins **1 redstone** et **3 bûches d'une même sorte** au dépôt (sinon `/give @s minecraft:redstone 1`, `/give @s minecraft:oak_log 3`), et du charbon dans le coffre du haut.
3. Tape `pionniere tortue`. Elle cuit la stone si besoin, fabrique, part par la gauche, passe derrière le lecteur et revient.
4. À vérifier :
   - une Mining Turtle (avec sa pioche) au sol derrière le lecteur, allumée ;
   - en l'ouvrant : « Nouvelle tortue : fermiere1 », puis le message de la fermière ; `label get` donne `fermiere1` ; `ls` montre `fermiere.lua`, `maj.lua`, `startup.lua`, `role` ; elle a du carburant (`refuel 0`, ou la ligne « Carburant ») ;
   - l'ordinateur central toujours en central après un Ctrl+R ;
   - aucun coffre cassé, la pionnière revenue face à la carrière.
5. Ctrl+R sur la tortue neuve : elle relance `fermiere` sans se réinstaller.

## 9. Registre des tortues (liaison avec le central)

Chaque tortue qui porte un **modem sans fil** envoie son état au central : au démarrage, puis **au plus toutes les 30 secondes** pendant qu'elle travaille (rôle, nom, position comptée depuis la base, orientation, carburant, ce qu'elle fait, dernier message). Les messages partent en diffusion sur le protocole rednet `regne`, sans attendre de réponse : **si le central est éteint ou absent, la tortue continue exactement pareil**. Le code est dans `radio.lua`, installé par `maj` sur toutes les tortues et le central (et copié par la disquette sur les tortues neuves).

**La pionnière** n'a que deux côtés : la pioche et l'établi. Elle équipe son modem **à la place de l'établi**, et ne reprend l'établi que le temps de fabriquer quelque chose, puis remet le modem. Elle ne le fait qu'une fois que le central a son propre modem : avant, un modem qu'elle porte sert au central. Si elle porte un modem **et** une perle, elle fabrique un modem neuf pour le central et garde le sien. Si elle n'en porte pas, elle en prend un dans le **coffre de dépôt** à son passage à la base, sinon elle s'en fabrique un (8 stone + 1 perle, `K.modemPionniere`).

**La fermière** équipe un modem sans fil s'il y en a un dans son inventaire, et s'annonce au démarrage.

**L'écran du central** montre le nombre de tortues, les muettes (rien reçu depuis 5 minutes), et pour chacune : nom, activité, position, carburant, puis depuis quand on a de ses nouvelles et son dernier message.

**Plusieurs bases.** Les modems Ender portent partout : chaque central entend les tortues de toutes les bases. La pionnière joint à son état le numéro de son central (`base`, fichier `base_central`) et ceux des tortues qu'elle a fabriquées (`filles`, fichier `usine`). Un central ne garde que les siennes ; les autres vont dans son fichier `ailleurs`, et `maj tout` ne les touche pas. Une tortue que personne ne réclame (éclaireuse) reste visible sur tous les centraux. Chaque central s'annonce sous le nom `central-<numéro>` : rednet refuse deux fois le même nom (« Hostname in use »).

**Noms.** Une tortue s'appelle par son rôle et le numéro de sa base : `pionniere1`, `bucheronne1`, `central1` à la base principale, `pionniere2`, `bucheronne2`, `central2` à la première colonie, et ainsi de suite. Une colonie lit son numéro dans le nom de sa pionnière (`label set pionniere3`, ou `pionniere colonie 3`), sinon c'est la 2. Le numéro d'ordinateur donné par le jeu, qui change à chaque partie, sert seulement en interne. La pionnière envoie la liste des noms avec son état ; le central l'affiche, prend le sien et envoie à chaque tortue déjà née un ordre `nom` (il faut que son `radio.lua` soit à jour : `maj tout`). Une bûcheronne née sans modem, donc invisible au central, en prend un au dépôt dès qu'il y en a un.

### Tester le registre en jeu

1. Fusionne la PR, puis `maj` dans la tortue **et sur l'ordinateur central**, et redémarre le central (Ctrl+R).
2. Donne à la pionnière un *Wireless Modem* (fabriqué à la main, ou par elle avec une deuxième perle : voir section 7).
3. Lance une commande, par exemple `pionniere atelier`. Au démarrage, l'établi doit passer dans son inventaire et le modem à sa place.
4. Sur l'écran du central : la pionnière apparaît, avec sa position et son carburant, et se met à jour toutes les 30 s environ.
5. Si l'atelier doit fabriquer (fours manquants), elle remet l'établi le temps de fabriquer, puis le modem.
6. Casse le modem du central (ou éteins le central) pendant qu'elle travaille : elle doit continuer sans broncher.
7. Laisse-la arrêtée plus de 5 minutes : le central la marque `MUETTE`.

### Mise à jour à distance (`maj` depuis le central)

Plus besoin d'aller voir une tortue pour lui faire un `maj` (par exemple la mineuse nomade, loin sous l'océan). Sur le **clavier de l'ordinateur central**, la ligne de commande est en bas de l'écran :

- `maj mineuse` : met à jour la tortue dont le nom ou le rôle contient « mineuse ». On peut aussi viser un nom exact (`maj bucheronne1`) ou toutes les tortues du registre (`maj tout`).
- `maj mineuse ma-branche` : prend les fichiers d'une branche (pour tester une PR).
- `annuler mineuse` (ou `annuler tout`) : retire l'ordre en attente.

**Comment ça marche.** L'ordre est écrit dans le fichier `ordres` du central. Une tortue n'écoute pas en permanence (la Chunky Turtle ne parle que toutes les 5 min, le temps d'échanger son contrôleur de chunks contre le modem) : le central lui remet l'ordre **en réponse à son prochain état**, et la tortue écoute 1 s après chaque envoi. L'ordre reste donc en attente tant qu'elle n'a pas parlé (l'écran du central affiche `MAJ demandee, en attente`).

À la réception, `radio.lua` lance `maj.lua` (tout est téléchargé avant d'écrire quoi que ce soit), lit son compte rendu (fichier `maj_resultat`) et le renvoie au central : version et nombre de fichiers (`maj OK abc1234 (3 fichiers)`), `deja a jour`, ou la raison de l'échec (l'ordre reste alors, renvoyé 10 min plus tard). Si des fichiers ont changé, la tortue **redémarre à un point sûr** puis reprend son chantier seule, comme après n'importe quel redémarrage :

- **pionnière et mineuse** : juste après une sauvegarde de l'état (`sauver`), donc même au milieu d'un déplacement ou d'un échange avec le coffre Ender, dont l'étape est notée dans l'état ;
- **bûcheronne et fermière** : entre deux pas de sommeil (`radio.dormir`), au plus 1 min après.

Avec une Chunky Turtle, le contrôleur de chunks est remis avant le redémarrage. Ni `startup.lua` ni les fichiers `etat_*` ne sont touchés.

**Une dernière fois à la main.** Les tortues actuelles ne connaissent pas cet ordre : il faut un `maj` à la main (ou un reset) sur chacune pour installer le nouveau `radio.lua` et `maj.lua`, **et sur l'ordinateur central** (`maj`, puis Ctrl+R) pour la ligne de commande. Après, les mises à jour se font depuis le central. Le central lui-même se met à jour à la main.

## 10. Fermière : culture des perles (Ender Tendril)

La liane d'Ender Tendril se plante **sous** un bloc et pousse vers le bas, lentement (quelques heures). Elle porte une fleur tous les 4 blocs ; chaque fleur mûre donne une perle. En cassant un seul bloc, toute la liane tombe, et le bloc du bas rend toujours sa graine.

**La ferme est en surface, derrière la base.** Sous terre, l'eau l'a inondée : la liane ne pousse que dans l'air, et l'eau qui coule emporte la graine.

```
 vue de dessus                         vue de côté (une liane)
 z = -4  [berceau]                      cobblestone      y = 17
 z = -5            [entrée x=1]         graine           y = 16
 z = -6  [liane]   [allée]  [liane]     liane ...
 z = -8  [liane]   [allée]  [liane]     liane au sol     y = 0
 z = -10 [liane]   [allée]  [liane]     sol              y = -1
 z = -12 [liane]   [allée]  [liane]
          x = 0     x = 1    x = 2
```

1. Au premier démarrage, dans le berceau, elle se tourne vers le lecteur de disquette pour connaître son orientation.
2. Elle creuse d'abord sous l'allée (en z = -7) jusqu'à avoir 8 cobblestones, et rebouche le haut avec la terre. Puis elle dégage l'allée et les 8 colonnes (feuilles, troncs, bosses) et pose **une cobblestone en l'air** au-dessus de chaque colonne. Rien à ajouter au kit. L'eau qu'elle trouve dans la ferme est notée au journal.
3. Elle plante une graine sous le plafond de chaque colonne (4 avec les 4 graines du kit), en se mettant juste dessous puis en s'écartant.
4. Toutes les **30 minutes**, elle passe dans l'allée et regarde le bas de chaque colonne. Tant qu'une liane n'est pas au sol, elle monte vérifier que la graine est toujours là (au bout d'une heure de jeu, puis toutes les quatre), et la remplace sinon. Un `/time set` ne bloque pas ses minuteries. Quand une liane touche le sol, elle note l'heure ; elle monte dans l'allée lire l'**âge des fleurs** (0 à 15, environ 7 h pour mûrir, au hasard) et redescend dès qu'elle en voit une verte sur chaque liane du rang ; elle ne la casse que lorsque **toutes** les fleurs sont à 15 (casser la liane fait tomber les perles des seules fleurs mûres), ramasse ce qui tombe (perles, graines) et replante. Les contrôles sont espacés selon l'âge de la fleur la plus jeune (économie de carburant).
5. Après une récolte, elle monte déposer les perles dans le **coffre de dépôt**, par son côté droit (depuis (1, 0, -1)). Elle garde une graine par colonne ; les graines en trop vont au dépôt.
6. Sous 400 de carburant, elle va au **coffre carburant** par le côté (depuis (1, 1, 0), au-dessus du coffre à cuire) et se remplit jusqu'à 1500.

Elle reprend seule après un redémarrage ou un déchargement de chunk (fichiers `etat_fermiere` et `ferme`). Les tortues ne se creusent jamais entre elles : si l'une gêne, l'autre attend.

**Commandes** (Ctrl+T d'abord pour arrêter la boucle) : `fermiere` relance, `fermiere etat` résume les lianes (plantée depuis, au sol depuis, état du bloc vu), `fermiere recolter` fait une tournée en récoltant tout de suite les lianes au sol.

**Les perles et la pionnière** : pour un modem sans fil, la pionnière prend une vraie perle de l'Ender si elle en a, sinon une perle de liane (nom contenant `tendril` et `pearl`).

**À confirmer en jeu** : la durée réelle de pousse et de maturité (l'âge se lit sur l'état `age` du bloc `flowering_ender_tendril`), et le nom exact des perles récoltées. `fermiere etat` affiche l'état du bloc du bas : envoie une capture quand une liane est au sol, on ajustera.

### Tester la fermière en jeu

Au prochain départ : après sa naissance, 8 cobblestones en l'air derrière la base (x = 0 et 2, z = -6 à -12, à y = 17), 4 graines plantées dessous, la fermière garée en (1, 0, -5), aucun coffre ni bloc de la base cassé. Une partie dont la salle est déjà creusée sous terre la garde après `maj`. Plus tard : `fermiere etat`, puis les perles au coffre de dépôt après une récolte.

## 11. Bûcheronne : charbon de bois en boucle fermée

But : ne jamais manquer de charbon. Une tortue dédiée cultive des chênes ; la pionnière cuit leurs bûches en charbon de bois (1 charbon cuit 8 bûches, donc la boucle est très rentable).

**Fabrication** : donne **8 à 16 pousses de chêne** (`minecraft:oak_sapling`) au coffre de dépôt, puis `pionniere tortue bucheronne` (même usine que la fermière : 7 fer, 3 diamants ; la dotation de pousses est prise au dépôt). Les autres pousses restent au dépôt.

**Le bois** est en surface, derrière la base : 12 arbres (4 par rang, 3 rangs), un tous les 4 blocs, en x = 8, 12, 16, 20 et z = -10, -14, -18, à l'écart de la ferme des perles (puits en x = 1, salle sous x 0..2 et z -5..-12, où elle n'entre ni ne creuse jamais). Elle marche dans la voie x = 3 (le long de la ferme, pas dessus), dans les couloirs (z = rang + 1) et, d'un couloir à l'autre, dans les colonnes libres entre les arbres (x = 6, 10, 14, 18, 22 : jamais une pousse), ce qui évite de repasser par la voie à chaque rang. Réglages en tête de `bucheronne.lua` (`COLONNES`, `RANGS`, `ECART`, `X0`, `Z0`).

1. Toutes les 15 minutes (`ATTENTE`), elle passe au dépôt : elle y laisse ses bûches (et ses pousses au-delà de 16) et compte les bûches qu'il contient.
2. **Sol** : avant de planter, elle entre dans la case et regarde le bloc dessous. Terre, herbe, podzol… : bon. Pierre, sable, trou ou eau : elle le remplace par un bloc de terre. Elle garde 8 blocs de terre sur elle (le surplus des collines creusées est jeté) ; sans terre, elle en creuse sous un couloir. Elle regarde les arbres plantés depuis plus de 15 min de jeu (`POUSSE_MIN`). Une bûche devant elle = arbre adulte : elle coupe le tronc, balaie les feuilles du sommet (elles donnent des pousses, directement dans son inventaire), revient au couloir et replante.
3. **Elle coupe tous les arbres mûrs à chaque tournée** (`COUPES_PAR_TOUR` = 12), en serpentin ; les rangs tournent d'une tournée à l'autre. Elle s'arrête quand le dépôt atteindra 192 bûches (comptées en cours de tournée) : les arbres adultes restent debout, c'est une réserve gratuite. Si son inventaire n'a plus que 3 cases libres, elle va vider au dépôt avant de couper (aucune bûche perdue au sol).
4. **Dégagement** (une fois par emplacement, `degage` dans le fichier `bois`) : un chêne ne pousse que si le tronc (4 à 7 blocs) et un carré de 3 x 3 au-dessus du premier bloc sont libres, sinon la pousse reste pousse à jamais (colline, bloc de terre dessus). Avant de planter, ou sur une pousse déjà plantée, elle monte au-dessus de l'emplacement (sans jamais descendre sur la pousse) et casse tout ce qui gêne dans le 3 x 3 jusqu'à 7 blocs de haut, puis la colonne jusqu'à 14 tant qu'un bloc la ferme (gros chêne). Ça coûte environ 50 de carburant par emplacement, une seule fois. Un arbre qui a poussé prouve que la place est libre. Elle ne touche jamais à la base ni à la ferme des perles. Marche aussi sur la partie en cours après `maj` (aucun reset).
5. **Branches des gros chênes** (1 pousse sur 10) : en plus du tronc droit, un gros chêne a de grosses branches de bûches en diagonale ; coupées en laissant ces branches, elles restent en l'air, gardent les feuilles en vie (donc ni décomposition ni pousses) et les bûches sont perdues. En montant le tronc, elle regarde les 4 côtés de chaque case (tourner ne coûte rien), ainsi qu'une case au-dessus du sommet. Une bûche vue est une graine : elle suit les bûches de proche en proche comme un filon, diagonales comprises (elle entre dans les cases voisines vers l'extérieur et au-dessus et regarde leurs 6 faces), dans un rayon de 4 autour des troncs et pour au plus 250 de carburant par arbre, le retour toujours garanti (`peutContinuer`). Elle ne touche jamais au tronc d'un voisin. Le journal dit « Branches suivies en x,z : N case(s), N buche(s) en plus » (et « pas fini » si elle a dû s'arrêter : le site est alors revu d'en haut à la tournée suivante). **Ratissage unique** des anciens emplacements (arbres coupés avant ce suivi) : une fois par emplacement, depuis le haut de la colonne du tronc (jamais sur la pousse), jusqu'à 12 de haut, elle retrouve et coupe les branches laissées (« Branches laissees retrouvees »). Coût mesuré en simulation : de 10 à 15 de carburant par bûche récupérée, pour ~70 de gain une fois cuite.
6. **Carburant** : le tronc se coupe toujours, mais les feuilles du sommet ne sont balayées que si elle a moins de 3 pousses (`POUSSES_MIN`) : le balayage coûtait l'essentiel d'une coupe (~100 contre ~10 pour un tronc). Avant chaque travail, elle vérifie qu'il lui reste l'aller, le coût (moyenne mobile mesurée, dans `bois`) et le retour, plus une **réserve de 60** qu'elle ne dépense jamais ; sinon elle laisse le travail (« travail laissé faute de carburant »). Sous 500 elle fait le plein au coffre du haut (jusqu'à 900). Sous 150 sans charbon, elle brûle des bûches de sa récolte (15 chacune) avant de les déposer. Sous 40, elle ne bouge plus et attend du charbon ; un coffre vraiment vide n'est pas revisité avant 30 min (elle reprend autant de piles qu'il faut pour atteindre 900). **Tournée de dépannage** : entre 40 et 150 de carburant, sans charbon au coffre du haut et sans bûche sur elle, elle ne va plus au dépôt pour rien : elle coupe sans balayer les arbres mûrs les plus proches (réserve ramenée à 10, une coupe rapporte ~75 de carburant une fois les bûches brûlées pour ~10 de dépense), brûle ses bûches jusqu'à 150, puis revient au fonctionnement normal. Elle ne touche pas aux bûches du dépôt (réservées par la pionnière). Si le dépôt est illisible pour une vraie raison, le journal dit laquelle. Le journal donne la bûche rapportée et le carburant dépensé de chaque coupe.

**Côté pionnière** : à chaque passage à la base, elle reprend les bûches du dépôt au-delà de 16 et les met au coffre à cuire, tant que le coffre du haut a moins de 512 charbons (`CHARBON_VOULU`). Pour que ça tourne sans toi : `pionniere atelier veille` la garde à la base, elle repasse toutes les 10 min. Le charbon de bois cuit retourne au coffre du haut.

**Fours** : elle remplit désormais les fours par paquets de 8 (1 charbon cuit 8 items) : 6 minerais vont dans un seul four au lieu d'être étalés sur 3 (2 charbons gaspillés).

**Pousses, déchets, restes de cime** (PR « récolter plus de bois ») :
- Les feuilles d'un arbre coupé se décomposent en 1 à 2 minutes et lâchent des pousses, des bâtons et des pommes, qui restent 5 minutes par terre. Si le stock de pousses est sous 4, le passage est mis en file : elle continue de couper les arbres suivants, puis, 150 s après la coupe (et avant 280 s, les objets disparaissent à 5 min), elle **survole à y = 1 la cime (5 x 5 sans les coins)** et ramasse ce qui est au sol (`suckDown`), environ 25 de carburant pour 2 pousses, contre 90 pour balayer les feuilles. Le balayage n'a lieu que si le stock de pousses est à 0 (`POUSSES_MIN = 1`).
- **Terrain plus haut que la base** : elle plante et circule toujours à la hauteur de la base (y = 0), donc dans des couloirs creusés si le bois est plus haut. Le ramassage suit le relief (`suivreSol`) : elle monte sur les terrasses, jusqu'à y = 5 (`H_TALUS`), et ramasse devant elle et dessous.
- **Restes de cime** : le détecteur de feuilles persistantes (environ 50 de carburant) ne tourne plus après chaque arbre : seulement quand un suivi de branches a été interrompu (budget ou carburant), à la tournée suivante. Priorité de Frank : la production avant l'entretien du boisé.
- **Bois hérité** (`CIMES`, colonie) : la pionnière ne coupe que les troncs, donc des bûches restent en l'air. Si, à sa première tournée, la bûcheronne trouve une pousse ou 3 troncs déjà en place, elle survole une fois tout le bois après ses tournées (y 3 à 15, allées d'est en ouest, jamais dans l'axe des troncs) et suit chaque bûche vue. Environ 400 de carburant par tournée, environ 2 200 en tout au simulateur (28 Coal). Reprise à l'allée suivante après un arrêt. `bucheronne cimes` relance ce survol à la main. Journal : « Buches en l'air : N recuperee(s) » ; jalon « Bois nettoye ».
- **Arbres naturels** croisés en route : les bûches rencontrées sont notées et suivies si un de ses emplacements est proche.
- **Déchets** : pommes et graines de blé sont jetés au parking ou en forêt, jamais face à un coffre (ils n'iront plus au dépôt). Les graines Ender Tendril ne sont jamais jetées.

**Commandes** : `bucheronne` relance, `bucheronne etat` résume les arbres.

**Chunks** : les arbres ne poussent que si leur chunk est chargé (comme la fermière) : en 24/7, prévoir le chargement de chunks de la base.

**À confirmer en jeu** : la durée de pousse, le nombre de pousses rendues par les feuilles (si le stock baisse, on balaie plus de feuilles), le terrain derrière la base (une colline est creusée ; le ciel doit rester dégagé au-dessus des arbres, la tortue ne vérifie pas la lumière).

### Tester la bûcheronne en jeu

1. Fusionne la PR. Dans la pionnière : `maj`. Mets 8 à 16 pousses de chêne au coffre de dépôt, puis `pionniere tortue bucheronne`.
2. La tortue neuve s'installe seule (« Nouvelle tortue : bucheronne1 ») et plante ses premières pousses.
3. Accélère avec `/time set` ou attends ; `bucheronne etat` montre l'âge de chaque pousse. Un arbre adulte est coupé à la tournée suivante (Ctrl+T puis `bucheronne` pour en forcer une).
4. Les bûches arrivent au dépôt ; `pionniere atelier veille` les cuit : le coffre du haut se remplit de charbon de bois.

## Réglages

En haut de `pionniere.lua` : listes `JETER` (items jetés), `JETER_MODS` (mods entiers jetés, `mekanism` pour l'instant, **sauf l'osmium** : minerai, brut, lingot, bloc sont gardés, plafond `K.LIMITE_OSMIUM` = 256 au dépôt, surplus à la poubelle seulement quand les purges sont actives, c'est-à-dire dépôt presque plein ; le brut est cuit en lingots jusqu'à `K.LIMITE_LINGOTS` = 128), `GARDER` (ce qu'elle garde sur elle), `JETER_EN_CHANTIER` (`false` par défaut : avec une poubelle, elle garde ses déchets jusqu'au retour ; `true` : elle les jette au sol en chantier, pour moins d'allers-retours), `CIBLE_CARBURANT`, `MARGE_CARBURANT`.

Récolte de sable : `RECOLTE_SABLE` (`false` = jamais de récolte automatique), `SABLE_MIN` (192 : seuil de départ), `RAYON_SABLE` (24 blocs), `PROFONDEUR_SABLE` (3 blocs par colonne), `DESCENTE_MAX` (3 blocs pour trouver le sol), `SABLE_SOUS_EAU` (`false` : la rivière n'est jamais creusée), `CARBURANT_SABLE` (1000). Le plafond est `LIMITE_SABLE` ci-dessous.

Central : `CENTRAL` (`false` = ne le fabrique jamais), `CENTRAL_MODEM` (`false` = pas de modem), `PIERRE_VOULUE` (32 stone gardées au dépôt), `PUITS_MAX` (48 : profondeur maximale du puits à cobblestone).

Usine : `ROLE_TORTUE` (`fermiere` : rôle par défaut des tortues fabriquées), `CHARBON_TORTUE` (16 charbons donnés à chaque tortue neuve), `DOTATION` (items du dépôt donnés selon le rôle : graines d'Ender Tendril pour la fermière).

Fermière (en haut de `fermiere.lua`) : `PLANCHER` (0 ; une salle déjà creusée sous terre reste en -14), `HAUTEUR` (17 : longueur des lianes, 4 fleurs ; une ferme déjà construite garde 9), `NB_RANGS` (4 rangs de 2 lianes), `AGE_MUR` (15 : âge d'une fleur mûre), `PAS_MIN` (600 s : espacement optimiste des contrôles par cran d'âge), `ATTENTE` (1800 s entre deux tournées), `CARBURANT_MIN` (400) et `CARBURANT_VISE` (1500).

Atelier : `NB_FOURS` (4), `CUIRE` (ce qui est cuit), `CUIRE_BUCHES` et `BUCHES_A_GARDER` (16), `LIMITE_SABLE` (256 : au-delà, le sable va à la poubelle), `LIMITE_VERRE` (128 : au-delà, le sable n'est plus cuit), `COMBUSTIBLE` (charbon, charbon de bois, bloc de charbon ; en plus, tout item dont le nom contient « coal », comme les blocs de charbon de bois de Mekanism, compte comme combustible et n'est jamais jeté), `ATTENTE_ATELIER` (30 s).

## Limites connues (à régler dans les prochaines briques)

- **Pas de GPS** : la position est comptée pas à pas depuis la base. Un pas interrompu par un arrêt est détecté grâce au carburant, mais si l'arrêt tombe pile pendant un **virage**, l'orientation peut être fausse. **À la base, elle se recale seule** : elle fait un tour sur elle-même et reconnaît le coffre de dépôt (c'est le coffre qui a le passage des fours à sa droite, vu depuis la tortue). Elle le fait au lancement de chaque commande, à chaque passage à la base et au retour d'une récolte de sable. Tu peux donc la poser dans n'importe quel sens à la base. Si elle a déjà vu un coffre à cuire et qu'il n'en reste qu'un des deux, elle ne se recale pas (fichier `base` de la tortue), pour ne pas confondre les coffres. Loin de la base, le GPS réglera ça.
- **Chunk** : si tu t'éloignes, le chunk se décharge et la tortue s'arrête ; elle reprend quand tu reviens. La Chunky Turtle d'Advanced Peripherals réglera ça.
- Si le carburant est illimité dans la config du serveur, la détection du pas interrompu ne marche pas.
- **Sans poubelle**, les blocs jetés restent au sol 5 minutes avant de disparaître (délai fixe en vanilla). Pour limiter le lag, la tortue garde ses déchets et ne les jette que quand son inventaire est presque plein, par piles entières : environ 10 fois moins d'items au sol. **Avec la poubelle**, plus rien au sol, mais un peu plus d'allers-retours car les déchets remplissent son inventaire.
- Elle s'arrête proprement si elle rencontre la roche-mère (bedrock), puis rentre à la base.
- Quand elle s'arrête, le message donne la vraie raison (par exemple `creusage refuse : No tool to dig with`).
- Le coffre de dépôt plein la fait attendre (message toutes les 30 s).
- **Sable** : sur la couche y = 1, elle creuse ce qui gêne. Ne construis rien à moins de 24 blocs de la base à cette hauteur (un bloc au-dessus des coffres), ou elle le traversera. Un arbre traversé reste suspendu en l'air. Le sable sous l'eau n'est pas récolté (`SABLE_SOUS_EAU`).
- **Usine** : une seule tortue par commande, et seulement quand tu tapes `pionniere tortue` (pas encore pendant une carrière). La tortue neuve reste dans le berceau tant que son programme ne la fait pas partir. Les diamants et la redstone viennent de la carrière : il faut creuser profond (diamants sous y = 16).
- **Atelier** : le cuivre est jeté (inutile aux tortues) par la pionnière comme par la fermière. Pour le garder un jour : retire-le de `JETER` (pionnière) et de `INUTILES` (fermière). La tortue fait le plein jusqu'à 2000 (`CIBLE_CARBURANT`) dans le coffre du haut, mais laisse toujours 32 charbons aux fours (`RESERVE_FOURS`) quand son trajet n'en demande pas plus. Les fours en cours de cuisson continuent sans elle et elle récupère les produits au passage suivant.

## Constellation GPS (`pionniere gps`)

Une seule constellation pour toutes les bases (`K.gpsVoulu`) : une colonie n'en pose pas, sinon `gps.locate` mélangerait deux jeux d'hôtes aux repères différents.

Voir « Constellation GPS » dans `docs/installation.md` : 4 ordinateurs hôtes avec modems Ender, fabriqués et posés par la pionnière à un passage à la base (un hôte par passage), dans le repère de la base. Code : section « Constellation GPS » de `pionniere.lua` (`K.gps`, `K.poserHoteGps`, positions dans `K.GPS_HOTES`), `radio.localiser()` dans `radio.lua` pour se localiser, programme de l'hôte écrit par le `startup.lua` de la disquette (fichier `gps_hote`). État dans le fichier `base_gps`. Tests : `lua5.4 tests/test_gps.lua`.

## Mineuse nomade (`pionniere nomade`)

Voir « Mineuse nomade » dans docs/installation.md. En bref : avec un coffre
Ender (mod Ender Storage) sur elle, la pionnière ne rentre plus : elle pose
le coffre, y vide son stock, y prend du charbon (brulé jusqu'a 2000), le
reprend, et continue. Etat : `etat.nomade`, `etat.echange` (pose, echange,
attente, reprise : reprenable apres un redemarrage), `etat.hub` / `hx` / `hz`
(hub courant, grille en spirale), `etat.transit`. Le central affiche
`nomade h<n> <reseau> coffre:<etape>`. Tests : `lua tests/test_nomade.lua`.

### Relève (mineuse + gardienne)

`K.ROLES_BASE` finit par « mineuse ». `mineuse.lua` (sur la disquette) telecharge
`pionniere.lua` (`maj mineuse`) puis lance `pionniere mineuse` (repere : le berceau,
`etat.sansBase`, `etat.nomade`). La pionniere, une fois la mineuse nee
(`usine.roles.mineuse`), passe en gardienne (`etat.gardienne`, `K.garder`) : fours,
sable, usine, et `K.jumeauService` toutes les `K.PAS_JUMEAU` s (jumeau en
(0, 0, -5), charbon en tete). Tests : `lua tests/test_releve.lua`.

Rythme des passages à la base (30 déc., `K.delaiPassage`) : 15 minutes
(`K.PAS_REPOS`) quand il n'y a rien à attendre. Après un passage qui a fabriqué
ou fini quelque chose, elle revient 30 s plus tard (`K.avance`) ; un lot en
cours (Infuser, Enrichment Chamber, Crusher, Crucible) la fait revenir quand il
doit être prêt, sans visite avant ; des fours qui cuisent, après 80 s puis en
doublant. Un lot en retard (la nuit, sans soleil) : 1, 2, 4, 8 puis 15 minutes.
Test : `lua tests/test_attentes.lua`.

Voeu de niveau : `K.jumeauService` met une cobblestone (`K.MARQUEUR_HAUT`) dans
le jumeau quand `K.reseauVoulu` dit « haut ». La mineuse la lit a chaque
echange (`K.lireVoeu`, `etat.voeuHaut`) et, a la fin d'un tronc
(`K.nouveauHub`), change de reseau (`K.changerNiveauNomade`) : chaque reseau
garde son hub (`hub`, `hx`, `hz`, `ox`, `oz`) et sa progression (`etat.autre`).

### Geo Scanner (mineuse nomade)

Advanced Peripherals 0.7.62b : `advancedperipherals:geo_scanner` (amélioration de
tortue, type de périphérique `geo_scanner`). Son `scan(8)` est gratuit : tous les
blocs d'un cube de 17, positions relatives dans les axes du **monde** (pas ceux de
la tortue). Vérifié dans le code du mod : sur une tortue, aucun carburant pour ce
rayon ; le « cooldown » de 2 s ne se déclenche pas sur une tortue dans cette
version (il est stocké comme une durée, pas comme une date), mais la mineuse
réessaie quand même si le message « on cooldown » revient (`K.geoScanSur`).

- **Fabrication** (`K.avoirScanner`, `K.scannerGeo`, par la gardienne, à la base) :
  4 diamants + modem filaire (bloc) + boîtier de périphérique + observateur + 2 blocs de
  redstone. En tout 4 diamants, 10 fers, 8 stone, 6 cobblestone, 1 quartz et
  30 redstone (en plus de la réserve de 16). Pendant l'attente, la poudre de blaze
  laisse 30 redstone de plus (`K.reserveRedstone`).
- **Livraison** : le scanner est posé en première case du coffre jumeau
  (`K.jumeauService`, `etat.scannerPose`) ; la mineuse le sort du coffre Ender à son
  prochain échange (`K.prendreScannerEnder`). Quand il a quitté le coffre
  (et n'est pas sur la gardienne), `etat.scannerLivre`.
- **Côté** : le scanner prend la place du contrôleur de chunks (ou du modem, ou de
  l'établi) le temps d'un scan (`K.avecScanner`), puis tout est remis. Après un arrêt
  en plein scan, `radio.restaurer` remet le contrôleur à la place du scanner.
- **Orientation** : au premier scan, elle pose une cobblestone dans une case libre,
  la voit au scan (axes du monde) et la reprend : `etat.geoF0` = vers où regarde son
  « devant » (0 nord, 1 est, 2 sud, 3 ouest). Trois « mauvaise roche » de suite
  refont le calibrage.
- **Minage guidé** (`K.geoApres`) : plus de branches ; un scan tous les 8 cases de
  tronc (`K.GEO_ESPACE`), les minerais à ≤ 14 cases de détour (`K.GEO_DETOUR_MAX`)
  et sans eau, lave, roche-mère ou machine sur le trajet sont notés (`etat.geo`),
  puis visités quand le tronc passe devant (`K.geoDetour` : de côté, puis en
  hauteur, filon suivi par `K.suivreFilon`, retour par le même chemin). Carburant
  vérifié avant de partir. Sans scanner, ou sans calibrage possible, elle mine comme
  avant (branches, flancs).

Tests : `lua tests/test_geo.lua`.

### Niveaux de la mineuse (haut y 16, or y -16)

Son fond est à fond + 9 (la pionnière : + 5), donc ses écarts sont plus petits :
`K.ECART_HAUT_NOMADE` = 69 (haut : y 16, pic du fer) et `K.ECART_OR_NOMADE` = 37
(or : y -16). `K.niveauCalcule` ; un réseau commencé à l'ancien niveau (haut à y 28)
finit son tronc, puis `K.ajusterNiveau` creuse le puits jusqu'au bon niveau au
premier hub neuf. La pionnière garde 24 et -16.

## Laine et Ender Chests (sans les 2 coffres du kit)

Quand la bûcheronne et la fermière sont nées et qu'il manque des Ender Chests pour la mineuse, la pionnière les fabrique. Pour les deux coffres : 8 Blaze Rod (24 poudres de blaze), 4 Obsidian, 2 laines, 2 coffres en bois et 2 perles. Si les 2 coffres du kit sont là, rien ne change.

- **La laine vient de String** (plus de mouton) : la pionnière fabrique un Crook (4 Stick) et le met au dépôt ; 4 String font 1 Wool blanche.
- **Essayer sans nouvelle partie** : Ctrl+T sur la gardienne, `pionniere laine`, puis `pionniere reprendre`. Elle fabrique 2 Ender Chests de plus ; la mineuse n'est pas touchée.
- **Même couleur** : la couleur de la laine donne la couleur du coffre. Il faut 2 laines de la même couleur, sinon les deux coffres ne partagent pas leur contenu.
- **Une couleur par base** : deux bases aux coffres de même couleur mélangeraient leurs contenus, à n'importe quelle distance. La base principale garde sa laine sans la teindre (blanche ; les coffres de `mineuse1`, faits avec la laine d’un mouton, sont gris foncé), la base 2 teint sa laine en bleu (2 Lapis Lazuli), la base 3 en bleu clair (1 Lapis Lazuli et 1 Bone Meal). Pas encore de couleur prévue au-delà (`K.LAINES`). Dans une colonie, des Ender Chests posés au dépôt par quelqu'un d'autre ne sont pas utilisés : le jeu ne dit pas leur couleur.
- **Rien n'est abîmé** : elle suit le relief à 2 blocs du sol, ne creuse que feuilles et herbes, et contourne la base et le bois de la bûcheronne (`K.LAINE_INTERDIT`). Au tout dernier recours, si aucun chemin n'existe, elle rentre en ligne droite comme la récolte de sable.
- **Obsidienne** : pendant sa sortie en surface, la pionnière remplit aussi un seau à la rivière (elle fabrique un 2e Bucket si elle a 5 fers, pour continuer à récolter la lave). Au fond, quand une source de lave est juste sous elle, elle recule d'une case, verse l'eau à la place qu'elle vient de quitter, reprend l'eau, puis creuse l'obsidienne. L'eau reste enfermée dans cette seule case (roche ou cobblestone devant, tortue derrière). Si le jeu s'arrête à ce moment, elle la reprend au redémarrage ; si le seau échoue, elle bouche la case avec une cobblestone. Celle qu'elle croise toute faite est creusée comme un minerai. `K.OBSIDIENNE_FAIRE = false` coupe le versement.
- **Essayer l'obsidienne** : pose une autre Mining Turtle au-dessus d'une source de lave, la case derrière elle libre, avec un Water Bucket et une Cobblestone, puis tape `pionniere obsidienne`.
- **Couper** : `K.LAINE = false`.

**Pousses à court** (bûcheronne). Sous 4 pousses sur elle, elle en reprend au dépôt (jusqu'à 16). Si elle a le Crook, elle casse avec lui les feuilles à portée du tronc (sans carburant) et balaie la cime dès qu'elle a moins de 4 pousses : Ex Deorum tire alors le butin de la feuille deux fois. Tant que le dépôt a moins de 64 pousses, elle ramasse aussi au sol, même avec des Shears si elle a déjà assez de feuilles.

## L'arbre à vers (bûcheronne, mod Ex Deorum)

Quand un Crook est au dépôt, la bûcheronne le prend et plante un chêne à part, devant la base, en x = 8, z = 6 (loin du bois : l'infestation gagne les feuilles voisines). Une fois l'arbre poussé, à la tournée suivante :

1. elle casse les feuilles au Crook jusqu'à trouver un Silkworm (1 % par feuille) ;
2. elle le pose sur une feuille et attend 4 minutes au-dessus de l'arbre ;
3. elle casse tout le feuillage au Crook (40 % + 10 % de String par feuille infestée), dépose les String, coupe le tronc et replante.

Le Crook prend la place du modem le temps de la récolte (mod `regne-recettes` 1.3.0). Sans ver trouvé, elle coupe l'arbre et recommence avec le suivant. Elle s'arrête après 8 String mises au dépôt ; `bucheronne vers` en redemande 8. Au journal : « Crook pris au depot », « Vers : un Silkworm pose », « Vers : N String ».

## Lave et Obsidian à la base : Porcelain Crucible (`K.creuset`)

Mods nécessaires : **Ex Deorum** et **regne-recettes** (`mods/regne-recettes-1.4.0.jar`). Ce petit mod maison ajoute deux recettes (8 Dirt autour d'un Water Bucket donnent 8 Clay Ball et rendent le Bucket ; un Chunk Loader sans Enchanting Table) et permet à une tortue de porter des Shears, un Crook ou un Scoop.

**Fabrication, une seule fois** : 8 Dirt et 1 Water Bucket pour l'argile, environ 150 pousses ou feuilles au Composter pour 7 Bone Meal, puis 7 Porcelain Clay Ball, un Unfired Porcelain Crucible et un four. Elle va remplir le Bucket à la rivière, à 24 blocs au plus. Il faut aussi environ 5 bûches, 3 fers si elle n'a pas de Bucket, et 1 charbon.

**Disposition** (la tortue travaille au-dessus, à y = 1) :

| Bloc | Position (x, y, z) |
|---|---|
| Composter | -2, 0, 1 |
| Porcelain Crucible | -3, 0, 1 |
| Torch, sous le Crucible | -3, -1, 1 |
| Moule : case où la lave devient Obsidian | -5, -1, 2 |
| Moule : source d'eau, versée une seule fois | -6, -1, 2 |

**Production** : 4 Cobblestone donnent 1 seau de lave en 8 min 20 s avec une Torch. La tortue verse la lave à côté de l'eau, elle durcit aussitôt, et elle creuse l'Obsidian. Elle en garde 4 au dépôt (`K.CREUSET_OBSIDIENNE`), de quoi faire une paire d'Ender Chests, et s'arrête là. Une fois le Crucible posé, la tortue ne cherche plus la lave du fond pour l'Obsidian.

**Feuilles** : quand le Bone Meal manque et que la bûcheronne est née, la gardienne met au dépôt une paire de Shears neuves (2 fers, une seule fois ; si le Controller n'a plus de case, elle les garde et réessaie). Pour la tonte, la gardienne fabrique sa propre paire et la garde sur elle : des Shears qui ont tondu sont refusées comme outil. La bûcheronne prend la paire neuve, et écrit au journal pourquoi quand elle n'y arrive pas. La gardienne termine le Crucible et son moule même après la naissance de la mineuse, et même si l'Obsidian des galeries suffit. Sur les arbres qu'elle coupe déjà, elle équipe les Shears à la place du modem et cueille les feuilles visibles depuis le tronc, sans déplacement de plus. Elle s'arrête quand le dépôt a 64 feuilles (`CIS.VOULUES` dans `bucheronne.lua`, 0 pour couper la fonction). Le Composter prend les feuilles avant les pousses. Il faut des Shears neuves : CC:Tweaked refuse un outil usé, mais elles ne s'usent pas sur la tortue. Sans regne-recettes 1.1.0, elle les rend au dépôt et l'écrit au journal.

**Pousses** : sans Shears, la bûcheronne ramasse au sol toutes celles qu'elle peut tant que le dépôt en a moins de 64 (`POUSSES_DEPOT`). La base en garde 16 (`K.COMPOST_POUSSES`), et 16 Sugar Cane (`K.COMPOST_CANNES`) ; le reste va au Composter.

**Essayer au labo** : `pionniere creuset`, sur la gardienne au repos (Ctrl+T) ou une tortue sans chantier à la base. Elle enchaîne tout jusqu'à une Obsidian de plus. Pour aller vite, mets au dépôt 7 Clay Ball, 7 Bone Meal, 1 Water Bucket, 1 Bucket, des bûches et de la Cobblestone. Ctrl+T l'arrête ; la commande reprend où elle en était (fichier `creuset`). `K.CREUSET = false` coupe tout.

**À vérifier en jeu** : les feuilles entières cueillies aux Shears, la recette des Clay Ball, le Composter cassé plein qui rend son Bone Meal, la lave puisée au Crucible, l'Obsidian dans le moule.

## Machines Mekanism, tier 1 (Metallurgic Infuser + Heat Generator)

Quand le central est posé, que la bûcheronne, la fermière et la mineuse sont faites (le GPS n'est plus attendu depuis le 23 déc. : il ne consomme que de l'or), la pionnière (ou la gardienne, à son passage à la base) fabrique (`K.machines`) un **Metallurgic Infuser** (4 fers, 2 fours, 2 redstones, 1 lingot d'osmium) et un **Heat Generator** (3 fers, 2 planches, 1 osmium, 2 lingots de cuivre, 1 four). Il lui faut 18 redstones au dépôt (16 de réserve), 40 cobblestones (3 fours + 16 pour sceller) et 1 bûche.

**Agencement (depuis la PR de la lave, 23 déc.).** Au bout de l'atelier, **enfoncés dans le sol à y = -1** : le Heat Generator en x = -8 (case G), le Metallurgic Infuser en x = -7. Autour de G, trois **cavités de lave** creusées : derrière (x = -9), à gauche (z = +1) et à droite (z = -1) ; l'avant touche l'infuseur, le dessous et le dessus restent pleins ou libres. Pour chaque cavité, la tortue y entre, regarde les quatre murs et le sol, scelle d'un bloc de cobblestone tout côté qui n'est pas solide, puis revient : la lave ne peut donc pas couler. Le générateur est posé de dessus en regardant l'ouest, donc sa face avant (la seule d'où sort l'énergie) regarde l'est, vers l'infuseur ; le journal note l'orientation lue (« attendu : face a l'est ») : **à vérifier en jeu**. Les cases (générateur, infuseur, cavités) sont protégées (`K.caseMachine`). Le dessus du générateur reste libre pour des Basic Universal Cable.

**Lave** (`K.laveGenerateur`) : un seau par cavité (3, `K.LAVE_VOULUE`) pris au dépôt. La tortue descend sur la case qui recouvre la cavité, verse le seau, remonte et **couvre la case de cobblestone** (la lave allume ce qui est inflammable au-dessus d'elle). Sans seau ni tank, le journal dit « il me faut N seau(x) de lave au depot, ou un Basic Fluid Tank rempli ». **Basic Fluid Tank (23 déc.)** : le kit peut donner un Basic Fluid Tank rempli de 3 seaux (6 avant le solaire) par Frank ; `K.puiserLave` le pose en (`K.X_TANK` = -10, 1, 0) depuis la case voisine du couloir (face à l'ouest) puis, avec un Bucket vide, `turtle.place()` face au tank donne un Lava Bucket (validé en jeu). Les seaux déjà au dépôt passent d'abord ; 3 seaux suffisent, l'Enrichment Chamber étant au solaire. Test : tests/test_machines.lua 2d et 2e. Chaque bloc de lave voisin donne 30 de chaleur par tick sans être consommé : environ 5 J/t pour 1 bloc, 33 J/t pour 3, 52 J/t pour 4 (estimation à confirmer en jeu avec `getProductionRate`). Un 4ᵉ bloc sous le générateur n'est pas prévu : il faudrait le remplir avant de poser le générateur. Après un reset, ce sera à la mineuse d'envoyer ces seaux par le coffre Ender.

**Migration.** Les machines posées à y = 0 par la PR 74 sont reprises au passage suivant (`K.retirerAncien`), puis reposées enfoncées, avec leurs cavités. Si elles ne se reprennent pas, le journal dit de les retirer à la main.

`pionniere machines` fait la même chose tout de suite, sans attendre les tortues (test ; refusé si un autre chantier est en cours). `K.MACHINES = false` désactive tout.

**Fabrication par le Metallurgic Infuser** (`K.infuseurService`, à chaque passage à la base, une fois les machines posées et au moins un seau de lave versé). La face du dessus de la machine sert d'entrée et de sortie, reconfigurée par ordinateur (`setMode ITEM TOP` : `EXTRA` pour la case d'infusion, `INPUT` pour l'entrée, `OUTPUT` pour reprendre le produit) : un passage charge la machine (matières prises au dépôt, charbon au coffre du haut) et la quitte, le passage suivant reprend ce qui est fini (`etat.infuseur`). Recettes (`K.RECETTES_INFUSEUR`) : **infused alloy** = 1 cuivre + 1 poudre de redstone ; **basic control circuit** = 1 osmium + 2 poudres de redstone ; **enriched iron** = 1 fer + 1 charbon (charbon de bois d'abord) ; **steel dust** = 1 enriched iron + 1 charbon, que le four cuit en **steel ingot**. Cibles pour une Enrichment Chamber (`K.CIBLES_MEK`) : 4 alloys, 2 circuits, 4 steel. Le réservoir d'infusion est vidé (`dumpInfuseType`) quand le genre change. Les redstones gardent la réserve de 16. Les produits sont gardés au dépôt (`K.MEK_GARDES`), le reste de Mekanism reste jeté. Si `setMode` est refusé, le journal le dit (« setMode refuse »). Pas encore fait : le Steel Casing, l'Enrichment Chamber et sa propre alimentation.

**Cuivre.** Le cuivre n'est plus jeté : le brut est gardé (plafond 128 au dépôt, surplus à la poubelle quand les purges sont actives) et cuit en lingots jusqu'à 64 lingots. Le minerai de cuivre n'est creusé et suivi que tant que le stock est sous 64 (`K.CUIVRE_ARRET`, « inconnu » au départ = on ne creuse pas : le stock n'est lu qu'au moment de fabriquer les machines), puis de nouveau sous 32 (on commence sous 32, on arrête à 64) (`K.CUIVRE_VOULU`) ; le stock est relu au dépôt quand elle y apporte du cuivre et quand les machines comptent leurs ingrédients. Test : `lua tests/test_machines.lua`.

**Copper Generator** (mod Generator Galore, `K.machinesCuivre`, essai au labo : `pionniere cuivre`). Premier courant de l'Infuser, à la place du Heat Generator, du Basic Fluid Tank et de la lave. Recette lue dans le jar 1.21.1-1.3.4 : 7 Copper Ingot, 1 Furnace, 1 Redstone Block. Avec l'Infuser, il faut 7 cuivre, 27 redstone (16 de réserve comprise), 4 fer, 1 osmium et 24 cobblestone. Il est posé en (-8, -1, 0), contre l'Infuser, sans câble ; la tortue y laisse tomber le charbon par le dessus.
- **Charbon** : 8 FE/t pendant 1920 ticks par Coal ou Charcoal, soit 38 400 J, presque 4 opérations. Il brûle même si l'Infuser est au repos : `K.nourrirCuivre` lit donc l'énergie déjà là et ne donne que ce qu'il faut pour le lot (`etat.machines.charbonBrule` compte). Au simulateur : 6 charbons jusqu'au premier Solar Generator, 8 jusqu'au second.
- **Vitesse** : 20 J/t pour une machine qui en demande 50, donc environ 25 s par opération.
- **Relais** : après l'Enrichment Chamber, l'Infuser reçoit son propre Solar Generator (`K.uniteSolaire`) et ne brûle plus rien. `K.SOLAIRE_INFUSEUR = false` le laisse au charbon.
- **Conditions** : central, bûcheronne et fermière faits (`K.ROLES_AVANT_CUIVRE`). Une base qui a déjà un Heat Generator, ou un kit avec Solar Generator et câble, garde son chemin. `K.CUIVRE_GEN = false` revient à la lave.
Test : tests/test_machines.lua 9.

**Solar Generator de l'Enrichment Chamber** (`K.solaire`, état dans `etat.machines.u2`). La seconde unité ne demande plus ni Heat Generator ni lave : la chambre est posée seule (`u2.sansLave`), puis l'Infuser fait 7 Infused Alloy et 2 Steel Ingot, et l'établi fabrique 3 Solar Panel, 1 Energy Tablet, 8 Basic Universal Cable et 1 **Solar Generator**. Coût total : 7 cuivre, 11 osmium, 3 or, 18 redstone, 3 fer, 6 verre et 4 charbon (recettes lues dans le code de Mekanism 10.7.20). Le Solar Generator ne donne son énergie que par le **dessous**, et le dessus de la chambre sert à la tortue : il est donc posé à côté, en (-6, 0, 4), sur un câble enfoncé en (-6, -1, 4) contre la chambre. Il produit 50 J/t en plein soleil (ce que la machine consomme), rien la nuit, beaucoup moins sous la pluie. La tortue lit `canSeeSun` depuis le dessus de la chambre : si le ciel est bouché en plein jour (9 h à 15 h), elle monte retirer feuilles et troncs au-dessus (`K.degagerCiel`, 3 essais). Une unité déjà posée avec son Heat Generator le garde, et reçoit le Solar Generator en plus. `K.SOLAIRE = false` revient à la lave. Test : tests/test_machines.lua 7.

**Kit solaire** (`m.sansLave`, `K.poserInfuseurSolaire`). S'il y a un Solar Generator et un Basic Universal Cable au dépôt au moment de fabriquer le Metallurgic Infuser, il n'y a ni Heat Generator, ni cavités, ni lave : câble en (-6, -1, 0), Solar Generator en (-6, 0, 0). Le second Solar Generator du kit sert à l'Enrichment Chamber. C'est ainsi que démarre une colonie ; l'Infuser ne travaille alors que le jour. Test : tests/test_machines.lua 8.

**Pourquoi l'Infuser garde sa lave, sans ce kit.** Il doit tourner avant qu'un Solar Generator existe : 7 alliages et 2 aciers demandent 11 opérations de 10 000 J. Trois blocs de lave donnent environ 32 J/t, jour et nuit, sans s'user ; avec du Charcoal seul, il en faudrait environ 130 (calcul d'après le code du Heat Generator, qui perd une bonne partie de la chaleur).

**Enrichment Chamber (seconde unité, z = +4), avant le solaire.** Quand l'Infuser a produit 2 Basic Control Circuit et 4 Steel Ingot (cibles `K.CIBLES_MEK`, sans réserve de plus) et que ses 3 seaux de lave sont posés, `K.chambre` fabrique un **Steel Casing** (4 acier, 4 verre, 1 osmium), l'**Enrichment Chamber** (**4 Redstone**, 2 circuits, 2 fers, le boîtier ; la recette Mekanism 1.21.x demande le tag `mekanism:alloys/basic`, qui ne contient que la poudre de redstone : l'Infused Alloy est dans `alloys/infused`, il n'en faut pas) et un **second Heat Generator**, puis les pose comme la première unité mais décalés de 4 en z : Heat Generator x = -8, chambre x = -7, trois cavités (x = -9, z = 3 et z = 5). Les 3 seaux de lave suivants (`K.laveGenerateur(true)`) et ~24 cobblestones sont pris au dépôt. Chaque machine a son propre générateur. Dès que le Steel Casing existe, l'Infuser ne refait plus d'acier (les poudres qui cuisent au four sont aussi comptées, `etat.acierFait`) ; une fois la chambre fabriquée, ses cibles tombent à 0 (`K.CIBLES_APRES`). État dans `etat.machines.u2`.

**Service de l'Enrichment Chamber.** Une fois posée et alimentée en lave, `K.chambreService` prend au dépôt des lots de 48 bruts au plus (osmium, cuivre, fer, or ; multiple de 3), les dépose dans la machine (face du dessus réglée par `setMode` en INPUT, puis OUTPUT pour reprendre), et au passage suivant récupère les poudres (3 bruts → 4 poudres, vérifié dans les recettes Mekanism 1.21.x), que les fours cuisent en lingots. L'osmium et le cuivre ne sont enrichis que tant que leurs lingots sont sous `K.LIMITE_LINGOTS`. Dès que la chambre est posée, ces bruts ne vont plus aux fours : ils restent au dépôt pour la chambre.

### Détours : carburant, place, redémarrages

Un détour demande `2 x chemin + K.FILON_MAX + K.RESERVE_NOMADE + 10` de carburant
(72 au minimum). La mineuse roule souvent à 40-160 : avant chaque détour,
`K.geoDetour` brûle donc le charbon de l'inventaire (`refaireLePleinInventaire`) ;
sans charbon (ou sans 3 cases libres), `K.geoApres` fait un échange sur place avec le
coffre Ender, puis retente une fois. La cible n'est effacée qu'une fois le détour fini
(`g.encours` : un redémarrage en plein détour le refait). Les détours vraiment
abandonnés (chemin, liquide, carburant, place) sont comptés (`etat.geoAb`) et résumés
en une ligne au scan suivant : « Detours abandonnes depuis le dernier scan : … ».

## Départ avec un Storage Controller (23 déc., ancien départ)

Test : `lua tests/test_depart_controller.lua` (kit réel dans un Controller de 16 cases, 4 Drawers 2x2 posés à la main). Trouvé et corrigé : `deposer` attendait sans fin quand le Controller n'avait plus de case (une case = un type d'objet) ; elle garde maintenant l'objet refusé sur elle (`etat.refuses`, une ligne au journal) et continue. `buchesDuDepot` réserve `K.STOCK_BUCHES` (10) bûches de plus, tant que le massif n'est pas plein, pour que le premier agrandissement (kit de 32 bûches, 16 gardées + 10) ait lieu au premier passage. Le simulateur sait modéliser un Controller (`tiroirs = true` : une case = un type, jusqu'à 512).

## Kit de la prochaine colonie (`K.kitColonie`)

La gardienne garde au dépôt **un Bucket et un Storage Controller** de rechange, pour
le kit de la prochaine colonie. À chaque passage à la base, une fois le Geo Scanner
fait, elle fabrique ce qui manque avec ce qui dépasse les réserves :

- **Bucket** : 3 lingots de fer, à partir de 35 (réserve de 32 intacte).
- **Storage Controller** : 9 bûches, 9 quartz, 7 stone, 3 redstone. Il faut 13 quartz,
  23 stone, la réserve de redstone + 3, et 25 bûches (35 tant que le massif de Drawers
  n'est pas plein). Recette (Functional Storage 1.5.7) : **2** Drawers 1x1, 2 blocs de
  quartz, 1 comparateur, 4 stone.
- **3 Solar Generators et 8 Basic Universal Cable** (`K.colonieSolaire`, un pour le
  Crusher, l'Infuser et la chambre), une fois l'Enrichment Chamber de la base au solaire
  et le GPS fini (son or passe d'abord). L'Infuser fait les alliages et l'acier, un Solar
  Generator à la fois. Coût des trois : 21 cuivre, 33 osmium, 9 or, environ 50 redstone,
  5 fer, 18 verre au plus ; la réserve de 32 fers reste intacte.
  `K.COLONIE_SOLAIRES = 0` coupe cette partie et le Crusher.
- **Crusher** (`K.colonieBroyeur`), après les Solar Generators : 4 redstone, 2 Basic
  Control Circuit, 1 Steel Casing (4 Steel Ingot, 4 verre, 1 osmium) et 2 Lava Buckets
  (recette lue dans le code de Mekanism 1.21). L'Infuser fait les circuits et l'acier.
  La lave vient du Porcelain Crucible (`K.creusetLave`), 4 Cobblestone par seau ; les
  2 seaux vides sont rendus. Tant qu'elle les remplit, la pionnière ne brûle pas ses
  Lava Buckets comme carburant (`etat.colonieLave`). `K.COLONIE_BROYEUR = false` le coupe.

S'il ne manque que le bois et que le coffre du haut a au moins 64 charbons
(`K.CHARBON_BAS`), les bûches nécessaires restent au dépôt au lieu d'être cuites
(`etat.colonieBuches`). Le journal dit « Kit de colonie : ... » avec ce qui manque, ou
« complet ». Un exemplaire retiré du dépôt est refabriqué. `K.COLONIE = false` coupe tout.
Test : `lua tests/test_colonie.lua`.

## Éclaireuse (`eclaireuse.lua`)

Elle cherche seule le site d'une nouvelle colonie, aplanit la base et revient à son point de départ. Essayée au simulateur seulement.

**Équipement** (posé à la main pour l'instant) : une Mining Turtle, un Chunk Controller, un Geo Scanner, 1 Cobblestone, 1 Furnace, 2 piles de charbon, et un Wireless Modem pour la suivre au central. Pose-la sur une case avec le ciel libre au-dessus.

```
wget run https://raw.githubusercontent.com/ftibo33/regne-des-robots/main/tortues/maj.lua eclaireuse
eclaireuse [nord|est|sud|ouest] [distance]
```

Sans argument : vers l'est, à 2500 blocs. Pour un essai : `eclaireuse est 200`.

| Commande | Effet |
|---|---|
| `eclaireuse reprendre` | reprend après un arrêt (automatique au redémarrage) |
| `eclaireuse retour` | arrête la recherche et rentre |
| `eclaireuse abandon` | oublie la recherche sans bouger (tortue cassée puis reposée ailleurs) |
| `eclaireuse bilan` | affiche le site retenu |

Les positions sont données depuis le point de départ, dans les axes du monde : ajoute X et Z aux coordonnées F3 du départ pour aller voir le site.

**Ravitaillement** : avec un Furnace dans son inventaire, quand sa réserve devient courte, elle coupe des troncs vus au scan et cuit les bûches en charbon de bois, en attendant posée au-dessus du four. Elle ne touche pas aux arbres autour d'un site retenu.

**Recherche** : le premier terrain convenable. La colonie apportera son eau, son sable et ses pousses, il n'y a donc ni rivière, ni plage, ni arbres à chercher. Elle vole à la distance demandée puis suit une spirale, un scan tous les 32 blocs. Un scan avec plus d'un quart d'eau, moins de moitié de terre ou d'herbe, ou de la neige ou de la glace, suffit pour passer son chemin ; sinon elle examine 40 × 40 blocs (9 scans). **Un site est refusé** s'il y a de l'eau sur la base, la ferme ou le bois, un relief de plus de 2 blocs sur la base ou 3 sur le bois, plus de 12 colonnes de tronc sur la base, plus de 150 blocs à terrasser, ou moins de 60 % de terre ou d'herbe.

**Terrassement** : sur la base seulement (12 × 11 blocs), elle retire les bosses et les troncs et bouche les trous avec la terre récupérée (150 blocs au plus). Le bois et la ferme restent tels quels. Au central, sa position est comptée depuis son départ (X est, Z sud) ; au terminal, `outils/journaux.sh`, choix 6.

## Chercheuse (`chercheuse.lua`) : la station des abeilles

Première brique de la colonie de recherche. Elle installe sa station, récolte des ruches au Scoop et croise les espèces de Forestry génération après génération, sans fin. **Aucun croisement n'est écrit dans le programme** : elle lit les gènes de chaque princesse et tient un carnet.

- Premier essai réussi en jeu le 31 décembre 2026 : Common et Cultivated trouvées en 19 générations.
- Deuxième essai (Analyzer, fiches de traits, vitrine qui s'allonge, second Apiary) : simulateur seulement.

**Mods** : Forestry Community Edition 3.1.0, Patchouli 1.21.1-93, Advanced Peripherals, Mekanism et Mekanism Generators, Trash Cans, et `mods/regne-recettes-1.4.0.jar` (le Scoop devient un outil de tortue).

### Station du premier essai déjà en place

Tout reste où il est : tortue, abeilles, coffres, vitrine, `carnet`. Mettre dans l'inventaire de la tortue : 1 Analyzer, 1 Block Reader, 1 Solar Generator, 1 Basic Universal Cable, 1 Apiary, 1 Chest, 1 Item Trash Can, 16 Honey Can, 12 Item Frame, 32 Oak Sign, 64 Cobblestone, 64 Coal. Puis `maj` et `chercheuse`.

### Station neuve

**Terrain** : Plains ou Forest, loin de la base, un carré d'herbe plat de 9 × 9 blocs, ciel libre, sans construction. La tortue se pose au milieu. Il faut des chunks chargés : un Chunk Loader dans l'inventaire, elle le pose.

**Inventaire** (Mining Turtle, Diamond Pickaxe d'un côté, Scoop neuf déjà équipé de l'autre, sinon il manque une case) : la liste ci-dessus avec 2 Apiary et 3 Chest, plus 3 Forest Hive, 3 Meadows Hive, 8 Dandelion (ou Poppy), 1 Chunk Loader (facultatif).

```
wget run https://raw.githubusercontent.com/ftibo33/regne-des-robots/main/tortues/maj.lua chercheuse
chercheuse
```

| Commande | Effet |
|---|---|
| `chercheuse reprendre` | reprend après un arrêt (automatique au redémarrage) |
| `chercheuse carnet` | espèces connues et couples essayés |
| `chercheuse carnet Common` | fiche complète d'une espèce |
| `chercheuse maison` | tortue reposée à sa place, face à l'Apiary |
| `chercheuse abandon` | oublie la station ; le fichier `carnet` reste |

**Station**, vue de la tortue (x à droite, y en haut, z devant) :

| Case | Bloc |
|---|---|
| (0, 0, 1) | Apiary de recherche, fleurs derrière |
| (-1, 0, 0) et (-1, 0, -1) | coffre double des abeilles |
| (1, 0, 0) | coffre du reste (Honey Combs) |
| (0, -1, 0) | Item Trash Can |
| (0, 0, -1), (0, 1, -1) | Analyzer, Block Reader au-dessus |
| (1, 0, -1), (1, 1, -1) | Basic Universal Cable, Solar Generator au-dessus |
| (2, 0, 1) | second Apiary, pour les Honey Combs |
| (3, 0, 1) | Chunk Loader |
| z = -3 et -4 | vitrine, de x = -2 à 1, puis 2, -3, 3, -4... jusqu'à 16 espèces |

**Gènes** : règle du labo, seules les abeilles passées par l'Analyzer livrent leurs gènes. Chaque fille y passe (100 mB de miel et 20 320 FE), et un seul drone par espèce, pour la fiche de traits. Une Honey Can vaut 10 analyses. Sans miel, elle le dit et continue en déduisant.

**Parents** : une fille porte deux espèces. Si une seule paire a pu donner la nouvelle venue, les parents sont certains ; sinon le carnet garde « (A ou B) x C », le panneau porte un « ? », et elle essaie plus souvent les couples qui lèvent le doute. Le panneau est alors refait.

**Espèces introduites** : une abeille du coffre qui n'est née ni ici ni d'une ruche est notée « introduite ». Elle est exposée, mais jamais croisée : si le climat ne lui convient pas, sa reine bloquerait l'Apiary, dont la tortue ne peut pas la sortir. De même, une princesse d'une espèce restée bloquée plus de 3 jours est mise de côté.

**Vitrine** : une colonne par espèce, avec un drone dans l'Item Frame, son nom, ses parents et la date dessous, ses traits au-dessus. Elle dégage elle-même feuilles, troncs et terre derrière le mur. S'il manque un Item Frame, du Cobblestone ou un Oak Sign, elle l'écrit au journal et la recherche continue.

**Second Apiary** : une princesse de réserve et les drones en trop de son espèce y font des Honey Combs, une visite par génération. Les drones au-delà de quelques cases par espèce vont à l'Item Trash Can.

Une génération prend au mieux un jour de jeu, donc 20 minutes. Si la reine n'a pas fini après 3 jours, elle l'écrit au journal (pluie, fleurs, ciel ou climat). Si la lignée s'éteint, elle s'arrête et demande un Hive. Journal : `outils/journaux.sh`, choix 7.

Test : `lua tests/test_chercheuse.lua` (ou avec des numéros de section : `lua tests/test_chercheuse.lua 3 4`).

## Colonie (`pionniere colonie`)

Même programme que `pionniere base`, avec `etat.surface.colonie` (fichier `depart`). Kit et marche à suivre : docs/installation.md, « Colonie ». Essayée au simulateur seulement.

- `K.poserBase` : pose les 4 Chests et y range le kit (`etat.poseBase` : repris par `pionniere reprendre`).
- `K.arbresColonie` : pousses aux 12 emplacements de la bûcheronne (x = 8 à 20, z = -10 à -18), sol refait au besoin, premiers arbres coupés, nouvelles pousses replantées.
- `K.creuserBassin` : 3 cases d'eau en ligne (2 sources versées, celle du milieu se refait) au premier des `K.BASSINS` qui convient, puis `K.cannesBassin` plante autour. Le bassin est interdit au creusement (`K.presDuBassin`).
- `K.poserBroyeur` : Crusher en (-2,-1,4), Basic Universal Cable en (-1,-1,4), Solar Generator en (-1,0,4). `K.broyeur` y passe des lots de `K.BROYEUR_LOT` = 32 : Cobblestone en Gravel, Gravel en Sand, un pour un. Il remplace la récolte de sable.
- `K.surfaceFaite` attend le premier Sand, au plus `K.COLONIE_TOURS` tours.

Test : `lua5.4 tests/test_colonie_partout.lua`.

## Chunk Loader (`K.poserChargeur`)

Un Chunk Loader (mod ChickenChunks) dans le coffre de dépôt : au passage à la base, la pionnière le pose sous terre en (6, -1, -7). Il charge 3 x 3 chunks, ce qui couvre la base et le bois de la bûcheronne sans `/forceload`. Cela vaut aussi pour une partie en cours. Pas encore vu en jeu.
