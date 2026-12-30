#!/usr/bin/env bash
# Affiche le journal des tortues, ou les jalons (grandes etapes) de toute la partie. Usage : ./journaux.sh [dossier du monde]
# Sans dossier : prend le monde habituel ci-dessous, sinon le monde joue le plus recemment.
# A chaque question, apres le numero : « 1 -30 » (30 dernieres lignes), « 1 -r drawer » (recherche),
# « 1 -r drawer -30 » (30 derniers resultats). La recherche et -30 lisent aussi journal.old.

HABITUEL="$HOME/Documents/curseforge/minecraft/Instances/Le règne des robots/saves/Monde de test"
MONDE="${1:-}"
if [[ -z $MONDE && -d $HABITUEL/computercraft/computer ]]; then MONDE=$HABITUEL; fi
if [[ -z $MONDE ]]; then
  echo "Recherche du monde..."
  dossier=$(find "$HOME" -type d -path '*/saves/*/computercraft/computer' -printf '%h\n' 2>/dev/null |
    while IFS= read -r d; do
      m=${d%/computercraft}
      printf '%s\t%s\n' "$(stat -c %Y "$m/level.dat" 2>/dev/null || echo 0)" "$m"
    done | sort -rn | head -n1 | cut -f2-)
  MONDE=$dossier
fi
ORDIS="$MONDE/computercraft/computer"
[[ -d $ORDIS ]] || { echo "Monde introuvable. Essaie : $0 /chemin/vers/saves/TonMonde"; exit 1; }

# « bucheronne2 » : le nom de la tortue (fichier « nom », sinon son role), sans l'ancien
# suffixe « -12 » (numero d'ordinateur, qui change a chaque partie)
nom_de() {
  local nom=""
  [[ -f $1/nom ]] && nom=$(tr -d '\r\n\t' < "$1/nom")
  [[ -n $nom ]] || nom=$(tr -d '[:space:]"' < "$1/role")
  printf '%s' "$nom" | sed -E 's/-[0-9]+$//'
}

# Les lignes d'avant ces noms citent des numeros d'ordinateur : « (#12) », « bucheronne #12 posee »
sans_numero() { sed -E 's/ \(#-?[0-9]+\)//g; s/ #-?[0-9]+ posee/ posee/'; }

# Dossiers des tortues qui ont ce role et un journal, la derniere active d'abord
tortues_de() {
  local d
  for d in "$ORDIS"/*/; do
    d=${d%/}
    [[ -f $d/role && -f $d/journal ]] || continue
    [[ $(tr -d '[:space:]"' < "$d/role") == "$1" ]] || continue
    printf '%s\t%s\n' "$(stat -c %Y "$d/journal")" "$d"
  done | sort -rn | cut -f2-
}

AIDE="Après le numéro : -30 (30 dernières lignes), -r mot (recherche). Exemple : 1 -r drawer -30"

# Lit « 1 -r drawer -30 » : NUMERO (vide si absent), et LIGNES et MOTIF seulement s'ils sont donnes
lire_choix() {
  local reste=$1
  NUMERO=""
  if [[ $reste =~ ^[[:space:]]*([0-9]+|[qQ])([[:space:]]+(.*))?$ ]]; then NUMERO=${BASH_REMATCH[1]}; reste=${BASH_REMATCH[3]}; fi
  if [[ $reste =~ ^(.*[[:space:]])?-([0-9]{1,6})[[:space:]]*$ ]]; then LIGNES=$((10#${BASH_REMATCH[2]})); reste=${BASH_REMATCH[1]}; fi
  if [[ $reste =~ ^[[:space:]]*-([0-9]{1,6})[[:space:]]+(-r.*)$ ]]; then LIGNES=$((10#${BASH_REMATCH[1]})); reste=${BASH_REMATCH[2]}; fi
  if [[ $reste =~ ^[[:space:]]*-r[[:space:]]+(.*[^[:space:]])[[:space:]]*$ ]]; then MOTIF=${BASH_REMATCH[1]}; reste=""; fi
  [[ $reste =~ ^[[:space:]]*$ ]]
}

# Garde les lignes qui contiennent MOTIF (majuscules ou non), puis les LIGNES dernieres
filtrer() {
  local couleur=never
  [[ -t 1 ]] && couleur=always
  if [[ -n $MOTIF ]]; then grep -aiF --color=$couleur -e "$MOTIF" || echo "Rien avec « $MOTIF »."; else cat; fi |
    if [[ -n $LIGNES ]]; then tail -n "$LIGNES"; else cat; fi
}

# Affiche le journal d'une tortue de ce role ; s'il y en a plusieurs, demande laquelle
montrer_journal() {
  local liste i n=1 d nom rep
  mapfile -t liste < <(tortues_de "$1")
  if (( ${#liste[@]} == 0 )); then echo "Pas de journal pour cette tortue."; return; fi
  if (( ${#liste[@]} > 1 )); then
    echo
    for i in "${!liste[@]}"; do
      printf '%d. %-20s dernière ligne le %s\n' $((i + 1)) "$(nom_de "${liste[i]}")" "$(date -r "${liste[i]}/journal" '+%d/%m à %H:%M')"
    done
    [[ -n $LIGNES$MOTIF ]] || echo "$AIDE"
    read -rp "Laquelle ? (Entrée = 1) > " rep || exit 0
    if ! lire_choix "$rep"; then echo "$AIDE"; return; fi
    n=${NUMERO:-1}
    if ! [[ $n =~ ^[1-9][0-9]{0,3}$ ]] || (( n > ${#liste[@]} )); then echo "Pas de tortue à ce numéro."; return; fi
  fi
  d=${liste[n-1]}
  nom=$(nom_de "$d")
  printf '\n--- %s ---\n' "$nom"
  if [[ -n $LIGNES$MOTIF && -f $d/journal.old ]]; then cat "$d/journal.old" "$d/journal"; else cat "$d/journal"; fi |
    sans_numero | filtrer
  printf -- '--- fin : %s ---\n' "$nom"            # le titre a defile depuis longtemps
}

# Grandes etapes de toutes les tortues du monde, de la plus ancienne a la plus recente
# (fichier « jalons » de chaque tortue : « AAAA-MM-JJ HH:MM jN etape »)
jalons() {
  local d nom
  for d in "$ORDIS"/*/; do
    [[ -f ${d}role && -f ${d}jalons ]] || continue
    nom=$(nom_de "${d%/}")
    while read -r jour heure jeu etape; do
      printf '%s %s  %-5s %-16s %s\n' "$jour" "$heure" "$jeu" "$nom" "$etape"
    done < "${d}jalons"
  done | sort -s -k1,2 | sans_numero
}

ROLES=(pionniere bucheronne fermiere mineuse)
while true; do
  printf '\n=== %s ===\n1. Pionnière\n2. Bûcheronne\n3. Fermière\n4. Mineuse\n5. Jalons (toutes les tortues)\n6. Éclaireuse\n7. Chercheuse\nq. Quitter\n%s\n' "$(basename "$MONDE")" "$AIDE"
  read -rp "> " choix || exit 0
  LIGNES="" MOTIF=""
  if ! lire_choix "$choix"; then echo "$AIDE"; continue; fi
  case $NUMERO in
    [1-4])
      montrer_journal "${ROLES[NUMERO-1]}" ;;
    5)
      j=$(jalons)
      if [[ -n $j ]]; then echo; filtrer <<< "$j"; else echo "Pas encore de jalon dans ce monde."; fi ;;
    6)
      montrer_journal eclaireuse ;;
    7)
      montrer_journal chercheuse ;;
    q|Q) exit 0 ;;
    *) echo "Tape 1, 2, 3, 4, 5, 6, 7 ou q." ;;
  esac
done
