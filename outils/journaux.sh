#!/usr/bin/env bash
# Affiche le journal des tortues, ou les jalons (grandes etapes) de toute la partie. Usage : ./journaux.sh [dossier du monde]
# Sans dossier : prend le monde habituel ci-dessous, sinon le monde joue le plus recemment.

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

# Journal le plus recent de la tortue qui a ce role (son numero change a chaque monde)
journal_de() {
  local d recent=""
  for d in "$ORDIS"/*/; do
    [[ -f ${d}role && -f ${d}journal ]] || continue
    [[ $(tr -d '[:space:]"' < "${d}role") == "$1" ]] || continue
    [[ -z $recent || ${d}journal -nt $recent ]] && recent="${d}journal"
  done
  printf '%s' "$recent"
}

# Grandes etapes de toutes les tortues du monde, de la plus ancienne a la plus recente
# (fichier « jalons » de chaque tortue : « AAAA-MM-JJ HH:MM jN etape »)
jalons() {
  local d role
  for d in "$ORDIS"/*/; do
    [[ -f ${d}role && -f ${d}jalons ]] || continue
    role=$(tr -d '[:space:]"' < "${d}role")
    while read -r jour heure jeu etape; do
      printf '%s %s  %-5s %-11s %s\n' "$jour" "$heure" "$jeu" "$role" "$etape"
    done < "${d}jalons"
  done | sort -s -k1,2
}

ROLES=(pionniere bucheronne fermiere mineuse)
while true; do
  printf '\n=== %s ===\n1. Pionnière\n2. Bûcheronne\n3. Fermière\n4. Mineuse\n5. Jalons (toutes les tortues)\n6. Éclaireuse\nq. Quitter\n' "$(basename "$MONDE")"
  read -rp "> " choix || exit 0
  case $choix in
    [1-4])
      f=$(journal_de "${ROLES[choix-1]}")
      if [[ -n $f ]]; then echo; cat "$f"; else echo "Pas de journal pour cette tortue."; fi ;;
    5)
      j=$(jalons)
      if [[ -n $j ]]; then printf '\n%s\n' "$j"; else echo "Pas encore de jalon dans ce monde."; fi ;;
    6)
      f=$(journal_de eclaireuse)
      if [[ -n $f ]]; then echo; cat "$f"; else echo "Pas de journal pour cette tortue."; fi ;;
    q|Q) exit 0 ;;
    *) echo "Tape 1, 2, 3, 4, 5, 6 ou q." ;;
  esac
done
