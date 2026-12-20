# Tortue pionnière, brique 1 : la carrière

Programme de la tortue : `pionniere.lua` (il crée lui-même `startup.lua`).

## 1. Copier le programme dans la tortue

**Depuis GitHub (le plus simple)** : dans la tortue, tape
`wget run https://raw.githubusercontent.com/ftibo33/regne-des-robots/main/tortues/maj.lua pionniere`
Ensuite, pour récupérer les dernières versions après une fusion, tape juste `maj` (détails dans le README à la racine).

**En dépannage : glisser-déposer.** Télécharge `pionniere.lua`, ouvre la tortue (clic droit) dans Minecraft, puis fais glisser le fichier depuis l'explorateur Windows sur la fenêtre de la tortue. CC:Tweaked le copie tout seul. Tape `ls` pour vérifier qu'il est là.

**Sinon, par les dossiers du monde.** Dans la tortue, tape `id` pour connaître son numéro, puis `label set pionniere` (et crée un fichier bidon avec `edit test` puis Ctrl, Save, pour que le dossier existe). Copie ensuite `pionniere.lua` dans :
`curseforge\minecraft\Instances\<ton profil>\saves\<ton monde>\computercraft\computer\<id>\`

Pense à donner un nom à la tortue (`label set pionniere`) : une tortue nommée garde ses fichiers et son carburant quand on la casse et qu'on la ramasse.

## 2. Installer la base (monde créatif de test)

**Il faut une tortue avec une pioche** : une *Mining Turtle* (ou *Advanced Mining Turtle*). Une tortue sans outil peut avancer dans l'air mais ne peut rien creuser. Le programme vérifie maintenant ça au lancement.

**Quel monde pour tester ?** Un monde **normal** (type *Default*) en créatif, pas un monde plat. En superflat, la roche-mère est à 4 blocs sous l'herbe : la tortue ne peut creuser qu'une couche, puis s'arrête (`Roche-mere atteinte`). Si tu veux quand même tester en superflat, lance `pionniere 5 5 3`.

```
        [coffre carburant]          <- au-dessus de la tortue (charbon)
[coffre de dépôt] [TORTUE] → → →    la carrière commence devant elle
                  [poubelle]        <- sous la tortue (mod Trash Cans)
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

## Réglages

En haut de `pionniere.lua` : listes `JETER` (items jetés), `JETER_MODS` (mods entiers jetés, `mekanism` pour l'instant), `GARDER` (ce qu'elle garde sur elle), `JETER_EN_CHANTIER` (`false` par défaut : avec une poubelle, elle garde ses déchets jusqu'au retour ; `true` : elle les jette au sol en chantier, pour moins d'allers-retours), `CIBLE_CARBURANT`, `MARGE_CARBURANT`.

## Limites connues (à régler dans les prochaines briques)

- **Pas de GPS** : la position est comptée pas à pas depuis la base. Un pas interrompu par un arrêt est détecté grâce au carburant, mais si l'arrêt tombe pile pendant un **demi-tour**, l'orientation peut être fausse. Le GPS réglera ça.
- **Chunk** : si tu t'éloignes, le chunk se décharge et la tortue s'arrête ; elle reprend quand tu reviens. La Chunky Turtle d'Advanced Peripherals réglera ça.
- Si le carburant est illimité dans la config du serveur, la détection du pas interrompu ne marche pas.
- **Sans poubelle**, les blocs jetés restent au sol 5 minutes avant de disparaître (délai fixe en vanilla). Pour limiter le lag, la tortue garde ses déchets et ne les jette que quand son inventaire est presque plein, par piles entières : environ 10 fois moins d'items au sol. **Avec la poubelle**, plus rien au sol, mais un peu plus d'allers-retours car les déchets remplissent son inventaire.
- Elle s'arrête proprement si elle rencontre la roche-mère (bedrock), puis rentre à la base.
- Quand elle s'arrête, le message donne la vraie raison (par exemple `creusage refuse : No tool to dig with`).
- Le coffre de dépôt plein la fait attendre (message toutes les 30 s).
