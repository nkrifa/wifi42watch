#!/bin/bash
# Affichage de wifi42watch : le bilan a gauche, une animation au hasard a droite.
# Lance en continu par : wifi42_watch.sh --live   (alias wifi42watch)
# Usage : wifi42_watch.sh --live   mode direct (ce que fait wifi42watch)
#         wifi42_watch.sh --demo   enchaine toutes les animations sans pause (wifi42demo)
#         wifi42_watch.sh          un seul affichage, animation au hasard
#         wifi42_watch.sh 3        force l'animation n°3 (1 a 17)
DIR="${WIFI42_DIR:-$(cd "$(dirname "$0")" && pwd)}"
LOG="$DIR/wifi42.log"
export LC_ALL=fr_FR.UTF-8

# ---------- 0. mode direct : ecran alternatif (sans historique, rien ne defile) ----------
# wifi42_watch.sh --live [n] : redessine quand le journal change, a chaque minute,
# ou quand le panneau change de taille. Ctrl+C pour quitter.
if [ "$1" = "--demo" ]; then
	# wifi42_watch.sh --demo : enchaine toutes les animations, l'une apres l'autre, sans attendre.
	printf '\033[?1049h\033[?25l\033[2J'
	trap 'printf "\033[?25h\033[?1049l"; exit 0' INT TERM
	trap 'printf "\033[2J"' WINCH
	n=1
	while :; do
		WIFI42_LIVE=1 WIFI42_DEMO=1 "$0" "$n"
		[ $? = 3 ] && n=1 || n=$((n + 1))   # 3 = plus d'animation : on recommence a la 1
	done
fi
if [ "$1" = "--live" ]; then
	shift
	printf '\033[?1049h\033[?25l\033[2J'
	trap 'printf "\033[?25h\033[?1049l"; exit 0' INT TERM
	trap 'resized=1' WINCH
	last=""; lastmin=""; resized=""
	while :; do
		mt=$(stat -f %m "$LOG" 2>/dev/null || echo 0); min=$(date +%H:%M)
		# journal modifie, ou (hors wifi 42 depuis plus de 90 s) nouvelle minute pour l'heure
		if [ "$mt" != "$last" ] || [ -n "$resized" ] \
			|| { [ "$min" != "$lastmin" ] && [ $(( $(date +%s) - mt )) -gt 90 ]; }; then
			[ -n "$resized" ] && printf '\033[2J'
			resized=""; last=$mt; lastmin=$min
			WIFI42_LIVE=1 "$0" "$@"
		fi
		sleep 1
	done
fi
C=$'\033[36m'; G=$'\033[32m'; Y=$'\033[33m'; M=$'\033[35m'; D=$'\033[2m'; N=$'\033[0m'; R=$'\033[31m'
sp() { printf '%*s' "$1" ''; }
rep() { local s="" i; for ((i = 0; i < $2; i++)); do s+="$1"; done; printf '%s' "$s"; }

ssid=$(networksetup -getairportnetwork en0 2>/dev/null | sed 's/^Current Wi-Fi Network: //')
case "$ssid" in *"not associated"*|*Error*|"") ssid="hors ligne" ;; esac
mins=$(sort -u "$LOG" 2>/dev/null | grep -c "^$(date +%Y-%m-%d)")
hm() { printf '%dh%02d' $(( $1 / 60 )) $(( $1 % 60 )); }
TOT=$(hm "$mins")

# ---------- 1. le bilan, adapte a la taille du terminal, affiche sans ecran noir ----------
read -r ROWS COLS < <({ stty size < /dev/tty; } 2>/dev/null); ROWS=${ROWS:-${LINES:-24}}; COLS=${COLS:-${COLUMNS:-80}}
ADJ="$DIR/wifi42_ajustements.txt"
TODAY=$(date +%Y-%m-%d); MON=$(date +%Y-%m)
D7=(); L7=(); for i in 6 5 4 3 2 1 0; do D7+=("$(date -v-${i}d +%Y-%m-%d)"); L7+=("$(date -v-${i}d +%d)"); done
# chiffres du jour, des 7 derniers jours et du mois (le journal + les ajustements du mois)
read -r tmin first last mmeas mdays d1 d2 d3 d4 d5 d6 d7 < <(
	sort -u "$LOG" 2>/dev/null | awk -v t="$TODAY" -v mo="$MON" -v ds="${D7[*]}" '
	BEGIN { n = split(ds, D, " ") }
	{ c[$1]++; if ($1 == t) { if (f == "") f = $2; l = $2 }
	  if (substr($1, 1, 7) == mo) { mm++; if (!($1 in s)) { s[$1] = 1; nd++ } } }
	END { printf "%d %s %s %d %d", c[t], (f == "" ? "-" : f), (l == "" ? "-" : l), mm, nd
	      for (i = 1; i <= n; i++) printf " %d", c[D[i]]; print "" }')
madj=$(grep -v '^#' "$ADJ" 2>/dev/null | awk -v mo="$MON" '$1 == mo { s += $2 } END { print s + 0 }')
w7=$((d1 + d2 + d3 + d4 + d5 + d6 + d7))
padr() { printf '%s%s' "$1" "$(sp $(($2 - ${#1})))"; }   # complete a droite (accents compris)
cap() { printf '%s%s' "$(printf '%s' "${1:0:1}" | tr '[:lower:]' '[:upper:]')" "${1:1}"; }   # Majuscule initiale
B=$'\033[1m'
dashboard() {  # $1 = 0 complet, 1 sans lignes vides, 2 minimal
	local scol=$G pct fill w=24 bar lv cells="" labs="" k v mname
	[ "$ssid" = "42Paris" ] || scol=$R
	echo "${D}──${N} ${scol}${ssid}${N} ${D}·${N} $(cap "$(date +%A)") $(date +%d/%m) ${D}·${N} ${Y}$(date +%H:%M)${N} ${D}──${N}"
	[ "$1" = 0 ] && echo
	echo "$(padr "Aujourd'hui" 12)${B}${G}$(printf '%6s' "$TOT")${N}   ${D}${first} → ${last}${N}"
	pct=$((tmin * 100 / 480)); fill=$((tmin * w / 480)); [ $fill -gt $w ] && fill=$w
	[ $pct -ge 100 ] && bar=$Y || bar=$G
	echo "${bar}▕$(rep █ $fill)${N}${D}$(rep ░ $((w - fill)))${N}${bar}▏${N} ${bar}${pct} %${N}"
	[ "$1" = 0 ] && echo
	if [ "$1" != 2 ]; then
		lv=(" " "▁" "▂" "▃" "▄" "▅" "▆" "▇" "█")
		for v in $d1 $d2 $d3 $d4 $d5 $d6 $d7; do
			k=$((v * 8 / 480)); [ $k -gt 8 ] && k=8; [ $v -gt 0 ] && [ $k = 0 ] && k=1
			if [ $v = 0 ]; then cells+="${D}▁▁${N} "
			elif [ $v -ge 480 ]; then cells+="${Y}${lv[$k]}${lv[$k]}${N} "; else cells+="${G}${lv[$k]}${lv[$k]}${N} "; fi
		done
		for v in "${L7[@]}"; do labs+="$v "; done
		echo "$(padr "7 Jours" 12)$(printf '%6s' "$(hm $w7)")   ${cells}"
		echo "$(sp 21)${D}${labs}${N}"
	fi
	mname=$(cap "$(date +%B)")
	echo "$(padr "$mname" 12)$(printf '%6s' "$(hm $((mmeas + madj)))")   ${D}${mdays} j · Moy. $(hm $((mdays > 0 ? mmeas / mdays : 0)))${N}"
}
report=""
for try in 0 1 2; do
	report=$(dashboard $try)
	[ "$(printf '%s\n' "$report" | wc -l)" -lt "$ROWS" ] && break
done
printf '\033[?25l\033[H'
nlines=0; RW=()
while IFS= read -r l; do
	[ $nlines -gt 0 ] && printf '\n'
	printf '%s\033[K' "$l"
	nlines=$((nlines + 1)); v=$(printf '%s' "$l" | sed $'s/\033\\[[0-9;]*m//g'); RW[$nlines]=${#v}
done <<< "$report"
printf '\033[J'

# ---------- 2. les animations (FR = images, H = hauteur, DELAY, LOOPS) ----------
# Zone prevue : 34 colonnes x 7 lignes maximum.
join() { local IFS=$'\n'; printf '%s' "$*"; }

a_rocket() {  # 1. fusee 42 : monte, sort par le haut, puis repasse a l'horizontale
	local sky=("  *        .          *     .   " "      .         *          .    " " .        *          .        * " "     *        .           *     " "  .       .         *       .   " "     *          .        .      " "  .      *           .     *    ")
	local y r i f line flame ship=() side=() x a z W=32; FR=()
	# 1. montee verticale jusqu'a sortir par le haut
	for ((y = 7; y >= -4; y--)); do
		[ $((y % 2)) = 0 ] && flame="${Y}''${N}" || flame="${Y}\"\"${N}"
		ship=("  /\\  " " |42| " " /__\\ " "  $flame  ")
		f=()
		for ((r = 0; r < 7; r++)); do
			i=$((r - y)); line="${D}${sky[$r]}${N}"
			[ $i -ge 0 ] && [ $i -lt 4 ] && line="${D}${sky[$r]:0:12}${N}${ship[$i]}${D}${sky[$r]:18}${N}"
			f+=("$line")
		done
		FR+=("$(join "${f[@]}")")
	done
	# 2. passage horizontal (lignes 2 a 4) : derriere elle, la fusee decouvre ton temps du jour
	local HALF=() wt x0 c ch u
	halfbig "$TOT"; x0=$(((W - wt) / 2))
	for ((x = -10; x <= W + 2; x += 2)); do
		[ $(((x / 2) % 2)) = 0 ] && flame="~~" || flame="=-"
		side=("   |\\     " "  =[_42_]>" "   |/     ")
		f=()
		for ((r = 0; r < 7; r++)); do
			if [ $r -lt 2 ] || [ $r -gt 4 ]; then f+=("${D}${sky[$r]}${N}"); continue; fi
			i=$((r - 2)); line=""
			for ((c = 0; c < W; c++)); do
				u=$((c - x))
				if [ $u -ge 0 ] && [ $u -lt 10 ] && [ "${side[$i]:$u:1}" != " " ]; then   # la fusee
					if [ $i = 1 ] && [ $u -lt 2 ]; then line+="${Y}${flame:$u:1}${N}"; else line+="${side[$i]:$u:1}"; fi
				elif [ $i = 1 ] && [ $u -ge 0 ] && [ $u -lt 2 ]; then line+="${Y}${flame:$u:1}${N}"   # le feu
				elif [ $c -lt $x ] && [ $c -ge $x0 ] && [ $c -lt $((x0 + wt)) ]; then            # deja decouvert
					ch=${HALF[$i]:$((c - x0)):1}; line+="${Y}${ch}${N}"
				else line+="${D}${sky[$r]:$c:1}${N}"; fi
			done
			f+=("$line")
		done
		FR+=("$(join "${f[@]}")")
	done
	H=7; DELAY=0.09; LOOPS=1
}
a_coffee() {  # 2. mug 42 : la vapeur monte, il tremble, se fissure au milieu et se fend en deux sur ton temps
	local W=34 X=9 k g o r c t HALF=() wt tx lp rp i ch col L sh
	# le mug (16 x 7) : ligne 0 = vapeur ; la fissure passe entre le 4 et le 2
	local MG=("" " .-=========-.  " " |~~~~~~~~~~~|_ " " |    4 2    | \\" " |  -------  | |" "  \\_________/_/ " "'~~~~~~~~~~~~~' ")
	local CUT=(7 7 6 7 6 7 6)                                   # colonne de la fissure, ligne par ligne (zigzag)
	local CRK=(" " "v" "/" "\\" "/" "\\" "/")                   # son dessin
	local CF=$'\033[38;5;130m' WH=$'\033[1;37m'                 # cafe, porcelaine
	halfbig "$TOT"; tx=$(((W - wt) / 2))
	# canevas : lignes 0-6 = dessin, 7-13 = couleurs (w porcelaine, b cafe, c logo, d gris, y temps, s vapeur)
	cput() {  # cput ligne colonne texte couleur
		local i ch
		for ((i = 0; i < ${#3}; i++)); do ch=${3:$i:1}; [ "$ch" = " " ] && continue; put $1 $(($2 + i)) "$ch"; put $(($1 + 7)) $(($2 + i)) "$4"; done
	}
	mugpart() {  # mugpart colonne de-col a-col fissure(nb de lignes fissurees) : dessine les colonnes [de, a] du mug
		local r c ch col
		for ((r = 1; r < 7; r++)); do
			for ((c = $2; c <= $3; c++)); do
				if [ $r -le "$4" ] && [ $c = ${CUT[$r]} ]; then cput $r $(($1 + c)) "${CRK[$r]}" d; continue; fi
				ch=${MG[$r]:$c:1}; [ "$ch" = " " ] || [ -z "$ch" ] && continue
				case "$r$ch" in 2~) col=b;; [0-9][42]) col=c;; 4-) col=c;; 6*) col=d;; *) col=w;; esac
				cput $r $(($1 + c)) "$ch" $col
			done
		done
	}
	steam() { [ $(($1 % 2)) = 0 ] && cput 0 $((X + 4)) "(  )  (" s || cput 0 $((X + 4)) ")  (  )" s; }
	shot() {
		local r c line f=() k
		for ((r = 0; r < 7; r++)); do
			line=""
			for ((c = 0; c < W; c++)); do
				case "${CV[$((r + 7))]:$c:1}" in w) k=$WH;; b) k=$CF;; c) k=$C;; d) k=$D;; y) k=$Y;; s) k=$D;; *) k="";; esac
				line+="${k}${CV[$r]:$c:1}${N}"
			done
			f+=("$line")
		done
		FR+=("$(join "${f[@]}")")
	}
	FR=(); CW=$W
	# 1. la vapeur monte
	for ((t = 0; t < 6; t++)); do cv_init 14; steam $t; mugpart $X 0 15 0; shot; done
	# 2. il tremble
	for o in 1 -1 1 -1 1 -1; do cv_init 14; mugpart $((X + o)) 0 15 0; shot; done
	# 3. une fissure part du rebord et descend au milieu, en tremblant
	for ((k = 1; k <= 6; k++)); do o=$(((k % 2) * 2 - 1)); cv_init 14; mugpart $((X + o)) 0 15 $k; shot; done
	cv_init 14; mugpart $X 0 15 6; shot; shot
	# 4. il se fend en deux : les moities s'ecartent et devoilent ton temps
	split() {  # split ecart penche : les deux moities, ecartees de g, penchees de L
		local g=$1 L=$2
		cv_init 14
		# chaque ligne se coupe a sa colonne de fissure (bord en zigzag) :
		# moitie gauche = colonnes avant la fissure, moitie droite = colonnes apres
		for ((r = 1; r < 7; r++)); do
			c=${CUT[$r]}; sh=$(((7 - r) * L / 2))   # L > 0 : les moities penchent vers l'exterieur (le haut d'abord)
			lp=${MG[$r]:0:$c}; rp=${MG[$r]:$((c + 1))}
			for ((i = 0; i < ${#lp}; i++)); do ch=${lp:$i:1}; [ "$ch" = " " ] && continue
				case "$r$ch" in 2~) col=b;; [0-9][42]) col=c;; 4-) col=c;; 6*) col=d;; *) col=w;; esac
				cput $r $((X - g - sh + i)) "$ch" $col; done
			for ((i = 0; i < ${#rp}; i++)); do ch=${rp:$i:1}; [ "$ch" = " " ] && continue
				case "$r$ch" in 2~) col=b;; [0-9][42]) col=c;; 4-) col=c;; 6*) col=d;; *) col=w;; esac
				cput $r $((X + g + sh + c + 1 + i)) "$ch" $col; done
			# ton temps n'apparait que dans l'ouverture, entre les deux moities
			if [ $r -ge 2 ] && [ $r -le 4 ]; then
				for ((i = X - g - sh + c; i <= X + g + sh + c; i++)); do
					t=$((i - tx)); [ $t -ge 0 ] && [ $t -lt $wt ] || continue
					ch=${HALF[$((r - 2))]:$t:1}; [ "$ch" = " " ] || cput $r $i "$ch" y
				done
			fi
		done
	}
	for g in 1 2 3 4 5 6 7 8 9 9; do split $g 0; shot; done
	# 5. les deux moities basculent et tombent sur le cote ; le cafe se renverse sous ton temps
	local FLL=(" .--------." "(=~~ 4 --/" ) FLR=(".--------. " "\\-- 2 ~~=)")   # couchees : rebord vers l'exterieur
	fallen() {  # fallen ligne_du_haut flaque : les moities couchees, de part et d'autre de ton temps
		local r i ch col
		cv_init 14
		for r in 0 1 2; do cput $((r + 2)) $tx "${HALF[$r]}" y; done
		for r in 0 1; do
			for ((i = 0; i < 11; i++)); do
				ch=${FLL[$r]:$i:1}; [ -n "$ch" ] && [ "$ch" != " " ] && { case $ch in "~") col=b;; [4-]) col=c;; *) col=w;; esac; cput $(($1 + r)) $i "$ch" $col; }
				ch=${FLR[$r]:$i:1}; [ -n "$ch" ] && [ "$ch" != " " ] && { case $ch in "~") col=b;; [2-]) col=c;; *) col=w;; esac; cput $(($1 + r)) $((W - 11 + i)) "$ch" $col; }
			done
		done
		[ "$2" -gt 0 ] && cput 6 $((W / 2 - $2)) "$(rep '~' $((2 * $2)))" b
		shot
	}
	split 9 1; shot                                                # elles penchent...
	fallen 4 0; fallen 5 0                                         # ... tombent et touchent le sol
	for k in 1 2 3 4 5 6 6 6 6 6; do fallen 5 $k; done             # le cafe s'etale
	H=7; DELAY=0.15; LOOPS=1
}
a_snail() {  # 3. l'escargot traverse le pre, sort a droite, revient et deroule ton temps
	local x grass HALF=() wt x0 rs r; FR=(); CW=30
	grass="${G},,,${M}*${G},,,,,,${Y}*${G},,,,,,,,${M}*${G},,,,,,${Y}*${G},,,${N}"
	halfbig "$TOT"; x0=$(((CW - wt) / 2))
	paint() {  # paint ligne_texte ligne_couleurs : d = bave (gris), y = coquille (jaune), g = corps (vert)
		local c out="" k
		for ((c = 0; c < CW; c++)); do
			case "${2:$c:1}" in d) k=$D;; y) k=$Y;; g) k=$G;; *) k="";; esac
			out+="${k}${1:$c:1}${N}"
		done
		printf '%s' "$out"
	}
	snailframe() {  # 3 lignes de texte (jaune), coquille, corps + bave, herbe
		FR+=("$(join "${Y}${CV[0]}${N}" "${Y}${CV[1]}${N}" "${Y}${CV[2]}${N}" "$(paint "${CV[3]}" "${CV[6]}")" "$(paint "${CV[4]}" "${CV[5]}")" "$grass")")
	}
	# 1. aller : vers la droite, jusqu'a sortir de l'ecran
	for ((x = 0; x <= CW; x += 2)); do
		cv_init 7
		put 4 0 "$(rep . $x)"; put 5 0 "$(rep d $x)"
		put 3 $((x + 1)) "_"; put 6 $((x + 1)) "y"
		put 4 $x "(@)_/"; put 5 $x "yyygg"
		snailframe
	done
	# 2. retour : vers la gauche, ton temps se deroule derriere lui
	for ((x = CW; x >= -6; x -= 2)); do
		cv_init 7
		rs=$((x + 5)); [ $rs -lt $x0 ] && rs=$x0
		for ((r = 0; r < 3; r++)); do
			[ $rs -lt $((x0 + wt)) ] && put $r $rs "${HALF[$r]:$((rs - x0))}"
		done
		if [ $((x + 5)) -lt $CW ]; then put 4 $((x + 5)) "$(rep . $((CW - x - 5)))"; put 5 $((x + 5)) "$(rep d $((CW - x - 5)))"; fi
		put 3 $((x + 3)) "_"; put 6 $((x + 3)) "y"
		put 4 $x "\\_(@)"; put 5 $x "ggyyy"
		snailframe
	done
	H=6; DELAY=0.1; LOOPS=1
}
a_boat() {  # 4. voilier : heurte un iceberg, coule, puis la voile ressort avec ton temps
	local s1="~~-~~-~~-~~-~~-~~-~~-~~-~~-~~-~~-~~-~~-~~" s2="-~~-~~-~~-~~-~~-~~-~~-~~-~~-~~-~~-~~-~~-"
	local W=32 IX=24 WH=$'\033[1;37m' x t d k o xs HALF=() wt
	local ICE=("" "" "  /\\" " /  \\" "/    \\_") TOPX=("" "" "" "" "")
	local BP=() BC=() SP=() SC=()       # BP : lignes du bateau (sans couleur), BC : les memes en couleur
	halfbig "$TOT"
	boat() {  # boat x : prepare le bateau a la colonne x
		BP=("$(sp $(($1 + 5)))|\\" "$(sp $(($1 + 5)))| \\" "$(sp $(($1 + 5)))|  \\" "$(sp $(($1 + 2)))___|___\\_" "$(sp $(($1 + 2)))\\  42   /")
		BC=("${BP[0]}" "${BP[1]}" "${BP[2]}" "${BP[3]}" "$(sp $(($1 + 2)))${Y}\\  42   /${N}")
	}
	sail() {  # sail x : la voile avec ton temps ecrit dessus (5 lignes + le mat)
		local p; p=$(sp $1)
		SP=("${p}|.$(rep - $((wt + 2))).") ; SC=("${SP[0]}")
		for k in 0 1 2; do SP+=("${p}|| ${HALF[$k]} |"); SC+=("${p}|| ${Y}${HALF[$k]}${N} |"); done
		SP+=("${p}|'$(rep - $((wt + 2)))'" "${p}|"); SC+=("${SP[4]}" "${SP[5]}")
	}
	scene() {  # scene decalage_vers_le_bas : assemble objet (BP/BC), iceberg, texte en haut a droite, mer
		local r i left pl f=()
		for ((r = 0; r < 5; r++)); do
			i=$((r - $1)); pl=""; left=""
			if [ $i -ge 0 ] && [ $i -lt ${#OP[@]} ]; then pl=${OP[$i]}; left=${OC[$i]}; fi
			[ ${#pl} -lt $IX ] && left+="$(sp $((IX - ${#pl})))"
			if [ -n "${TOPX[$r]}" ]; then left+="${Y}${TOPX[$r]}${N}"; else left+="${WH}${ICE[$r]}${N}"; fi
			f+=("$left")
		done
		f+=("${C}${s1:$o:$W}${N}" "${C}${s2:$o:$W}${N}")
		FR+=("$(join "${f[@]}")")
	}
	wreck() {  # wreck k s : mat casse tombe (etape k, 0 = encore debout) ; coque qui coule (etape s)
		local r c ch col i off line f=() MP=("|\\" "| \\" "|  \\") HP=("___|___\\_" "\\  42   /") mx my
		CW=$IX; cv_init 10
		# le mat et la voile cassent et tombent a l'eau, vers l'arriere (gauche)
		mx=$((17 - 3 * $1)); my=$1
		for i in 0 1 2; do [ $((my + i)) -lt 5 ] && put $((my + i)) $mx "${MP[$i]}"; done
		# la coque : avant (colonnes 20-22), puis milieu (17-19), puis arriere (14-16)
		for ((c = 0; c < 9; c++)); do
			case $((c / 3)) in 2) off=$2;; 1) off=$(($2 - 2));; *) off=$(($2 - 4));; esac
			[ $off -lt 0 ] && off=0; [ $off -gt 2 ] && off=2
			for i in 0 1; do
				r=$((3 + i + off)); ch=${HP[$i]:$c:1}
				if [ $r -lt 5 ]; then put $r $((14 + c)) "$ch"; [ $i = 1 ] && put $((r + 5)) $((14 + c)) "y"; fi
			done
		done
		for ((r = 0; r < 5; r++)); do
			line=""
			for ((c = 0; c < IX; c++)); do
				[ "${CV[$((r + 5))]:$c:1}" = y ] && line+="${Y}${CV[$r]:$c:1}${N}" || line+="${CV[$r]:$c:1}"
			done
			if [ -n "${TOPX[$r]}" ]; then line+="${Y}${TOPX[$r]}${N}"; else line+="${WH}${ICE[$r]}${N}"; fi
			f+=("$line")
		done
		f+=("${C}${s1:$o:$W}${N}" "${C}${s2:$o:$W}${N}")
		FR+=("$(join "${f[@]}")")
	}
	FR=(); t=0
	# 1. il avance vers l'iceberg
	for ((x = 0; x <= 12; x++)); do boat $x; OP=("${BP[@]}"); OC=("${BC[@]}"); o=$((t % 3)); scene 0; t=$((t + 1)); done
	# 2. le choc (le bateau est a la colonne 12 : coque 14-22, mat 17)
	TOPX=("CRAC !" "" "" "" ""); o=$((t % 3)); wreck 0 0; wreck 0 0; t=$((t + 1))
	# 3. le mat se casse et tombe a l'eau
	for k in 1 2 3 4 5; do o=$((t % 3)); wreck $k 0; t=$((t + 1)); [ $k = 1 ] && TOPX=("" "" "" "" ""); done
	# 4. la coque coule : l'avant, puis le milieu, puis l'arriere
	for d in 1 2 3 4 5 6; do o=$((t % 3)); wreck 5 $d; t=$((t + 1)); done
	# 5. des bulles, puis la mer redevient calme
	OP=(); OC=()
	for k in "o" "°" "." ""; do
		OP=("" "" "" "$(sp 17)$k" "$(sp 16)$k"); OC=("${OP[@]}"); o=$((t % 3)); scene 0; t=$((t + 1))
	done
	OP=(); OC=(); o=$((t % 3)); scene 0; t=$((t + 1))
	# 6. le mat remonte, avec la voile de l'eau avec ton temps ecrit dessus
	xs=$((IX - wt - 5)); [ $xs -gt 3 ] && xs=3; [ $xs -lt 0 ] && xs=0
	sail $xs; OP=("${SP[@]}"); OC=("${SC[@]}")
	for ((d = 5; d >= 0; d--)); do o=$((t % 3)); scene $d; t=$((t + 1)); done
	for k in 1 2 3; do o=$((t % 3)); scene 0; t=$((t + 1)); done
	H=7; DELAY=0.12; LOOPS=1
}
a_slot() {  # 5. machine a sous decoree : guirlande, enseigne, rouleaux, levier, bac a pieces
	local digits="${TOT//h/}" n w k i s col mid r1 r3 lev lights sign tray l9 r9 wk=-1 nc pile5 pile6 jack=0 LC=("$M" "$Y" "$C") win msg
	n=${#digits}; w=$((n * 4 + 5)); FR=()
	r1="  ${D}|${N}  ${D}.$(rep '---.' $n)${N}  ${D}|${N}"; r3="  ${D}|${N}  ${D}'$(rep "---'" $n)${N}  ${D}|${N}"
	center() { local l=$(((w - ${#1}) / 2)); printf '%s%s%s' "$(sp $l)" "$1" "$(sp $((w - l - ${#1})))"; }
	[ $mins -ge 480 ] && msg="JACKPOT !" || msg="ENCORE !"
	for ((k = 0; k <= n * 4 + 22; k++)); do
		# les rouleaux s'arretent un par un sur ton temps du jour
		s=""
		for ((i = 0; i < n; i++)); do [ $k -ge $((6 + i * 4)) ] && s+="${digits:$i:1}" || s+="$((RANDOM % 10))"; done
		[ "$s" = "$digits" ] && win=1 || win=0
		[ $win = 1 ] && [ $wk -lt 0 ] && wk=$k        # image ou la partie est gagnee
		[ $mins -ge 480 ] && [ $win = 1 ] && jack=1
		[ $win = 1 ] && col="$G" || col="$Y"
		# la guirlande d'ampoules qui clignote (plus vite une fois gagne)
		lights=""
		for ((i = 0; i < w; i++)); do
			if [ $(((i + k) % 2)) = 0 ]; then lights+="${LC[$(((i / 2 + k * (1 + win)) % 3))]}o${N}"; else lights+="${D}-${N}"; fi
		done
		# l'enseigne, qui clignote quand c'est gagne
		if [ $win = 1 ] && [ $((k % 2)) = 1 ]; then sign="${D}$(center "* $msg *")${N}"
		elif [ $win = 1 ]; then sign="${Y}$(center "* $msg *")${N}"
		else sign="${C}$(center "42 CASINO")${N}"; fi
		mid="  ${D}|${N}  ${D}|${N}"; for ((i = 0; i < n; i++)); do mid+=" ${col}${s:$i:1}${N} ${D}|${N}"; done; mid+="  ${D}|${N}"
		# le bac : des pieces tombent quand c'est gagne
		l9=$(((w - 9) / 2)); r9=$((w - l9 - 9))
		# jackpot : la machine crache des pieces, le bac se remplit puis deborde a cote
		nc=0; pile5=""; pile6=""
		[ $jack = 1 ] && nc=$((k - wk))
		if [ $nc -gt 0 ]; then
			tray="  ${D}|${N}$(sp $l9)${D}\\_${N}${Y}$(rep o $((nc > 5 ? 5 : nc)))${N}$(sp $((nc > 5 ? 0 : 5 - nc)))${D}_/${N}$(sp $r9)${D}|${N}"
			[ $nc -gt 5 ] && pile6=" ${Y}$(rep o $(((nc - 5) > 6 ? 6 : nc - 5)))${N}"
			[ $nc -gt 11 ] && pile5="${Y}$(rep o $(((nc - 11) > 4 ? 4 : nc - 11)))${N}"
			[ $((nc % 2)) = 1 ] && [ $nc -le 16 ] && sign="${Y}$(center "\$ JACKPOT ! \$")${N}"
		else tray="  ${D}|${N}$(sp $l9)${D}\\_______/${N}$(sp $r9)${D}|${N}"; fi
		if [ $k -lt 4 ]; then lev=("   " "   " "   " "--." "  ${M}o${N}"); else lev=("  ${M}o${N}" "  |" "  |" "--'" "   "); fi
		FR+=("$(join "  ${D}.${N}${lights}${D}.${N}" "  ${D}|${N}${sign}${D}|${N}${lev[0]}" "${r1}${lev[1]}" "${mid}${lev[2]}" "${r3}${lev[3]}" "${tray}${lev[4]}$([ -n "$pile5" ] && printf ' %s' "$pile5")" "  ${D}'$(rep '=' $w)'${N}${pile6}")")
	done
	H=7; DELAY=0.09; LOOPS=1
}
a_cat() {  # 6. le chat bondit sur une pelote : elle roule et ton temps s'ecrit en laine
	local x y bx k e legs eyes HALF=() wt x0 tx; FR=(); CW=34
	halfbig "$TOT"; x0=$(((CW - wt) / 2))
	catf() {  # catf x y yeux pattes : dessine le chat (3 lignes, ligne du haut = y)
		put $2 $1 " /\\_/\\"; put $(($2 + 1)) $1 "( $3 )"; put $(($2 + 2)) $1 "$4"
	}
	ball() {  # ball colonne_pelote colonne_debut_fil texte_jusqu_a : pelote, fil et laine (violet)
		local r
		put 5 "$1" "@"; put 12 "$1" "m"
		if [ "$1" -gt "$2" ]; then put 5 "$2" "$(rep '~' $(($1 - $2)))"; put 12 "$2" "$(rep m $(($1 - $2)))"; fi
		if [ "$3" -gt $x0 ]; then
			for ((r = 0; r < 3; r++)); do
				put $r $x0 "${HALF[$r]:0:$(($3 - x0))}"; put $((r + 7)) $x0 "$(rep m $(($3 - x0)))"
			done
		fi
	}
	shot() {  # transforme le canevas (7 lignes + 7 lignes de couleurs) en image
		local r c line f=()
		for ((r = 0; r < 6; r++)); do
			line=""
			for ((c = 0; c < CW; c++)); do
				[ "${CV[$((r + 7))]:$c:1}" = m ] && line+="${M}${CV[$r]:$c:1}${N}" || line+="${CV[$r]:$c:1}"
			done
			f+=("$line")
		done
		f+=("${D}$(rep '_' $CW)${N}")
		FR+=("$(join "${f[@]}")")
	}
	bx=16
	# 1. il arrive en marchant, la pelote l'attend
	for ((x = 0; x <= 6; x += 2)); do
		[ $((x % 4)) = 0 ] && legs=" > ^ <" || legs=" < ^ >"
		cv_init 14; catf $x 3 "o.o" "$legs"; ball $bx $bx 0; shot
	done
	# 2. il la fixe et se ramasse pour sauter
	for eyes in "o.o" "O.O" "O.O" "0.0"; do cv_init 14; catf 6 3 "$eyes" " >   <"; ball $bx $bx 0; shot; done
	# 3. il bondit sur la pelote
	for k in "8 2" "10 1" "12 2"; do read -r x y <<< "$k"; cv_init 14; catf $x $y ">.<" " / ^ \\"; ball $bx $bx 0; shot; done
	# 4. la pelote file vers la droite en deroulant son fil, qui ecrit ton temps au-dessus
	for ((k = bx + 2; k <= CW - 1; k += 1)); do
		tx=$k; [ $tx -gt $((x0 + wt)) ] && tx=$((x0 + wt))
		cv_init 14; catf 12 3 "o.o" " > ^ <"; ball $k $((bx + 2)) $tx; shot
	done
	# 5. il s'assoit, fier de lui
	for eyes in "^.^" "^.^" "-.-" "^.^"; do
		cv_init 14; catf 12 3 "$eyes" " > ^ <"; ball $((CW - 1)) $((bx + 2)) $((x0 + wt)); put 4 19 "~"; shot
	done
	H=7; DELAY=0.12; LOOPS=1
}
# ---------- outils de dessin : canevas CV ----------
cv_init() { local i b; printf -v b '%*s' "$CW" ''; CV=(); for ((i = 0; i < $1; i++)); do CV+=("$b"); done; }   # sans sous-processus
put() {  # put ligne colonne texte : ecrit dans le canevas CV (largeur CW), coupe aux bords
	local r=$1 x=$2 t=$3
	if [ "$x" -lt 0 ]; then [ $((-x)) -ge ${#t} ] && return; t=${t:$((-x))}; x=0; fi
	[ "$x" -ge "$CW" ] && return
	t=${t:0:$((CW - x))}
	CV[$r]="${CV[$r]:0:$x}${t}${CV[$r]:$((x + ${#t}))}"
}

a_glouton() {  # 7. le glouton (monstre a cornes) mange des bits, avale un grain de cafe et chasse le bug
	local W=34 IW=32 x g t k s px FRT=() HALF=() wt x0 REVEAL=-1 EAT=-1 CAFE=24 bonus=""
	halfbig "$TOT"; x0=$(((IW - wt) / 2))
	# pixel art (3 lignes d'ecran = 6 pixels) ; . = transparent
	# B contour  G corps  H cornes  W blanc (oeil, dents)  K noir  R bug  P points du bug
	local GO=(".H...H.." "BGGGGGB." "BGGWKGGB" "BGGGGBW." "BGGGGBW." ".BBBBB..")      # bouche ouverte, vers la droite
	local GC=(".H...H.." "BGGGGGB." "BGGWKGGB" "BGGGGGWB" "BGGGGGGB" ".BBBBBB.")      # bouche fermee
	local BG=("......" "......" "K...K." ".RRRRK" "RPRPRR" "K.K.K.")                  # le bug, vers la droite
	local BH=("......" "......" ".K.K.." ".RRRRK" "RPRPRR" ".K.K.K")                  # autre pas
	rev() { local i o; for ((i = 0; i < ${#1}; i++)); do o="${1:$i:1}$o"; done; printf '%s' "$o"; }
	pal() {  # pal mode lettre -> RGB (mode : n normal (jaune), d en feu (orange), p bug, f bug effraye)
		case "$1$2" in
			nB) RGB="120;85;10";; nG) RGB="250;215;55";; dB) RGB="120;30;10";; dG) RGB="255;105;35";;
			?H) RGB="190;45;35";; ?W) RGB="245;245;245";; ?K) RGB="25;25;25";;
			pR) RGB="225;50;50";; pP) RGB="30;30;30";; pK) RGB="40;40;40";;
			fR) RGB="90;120;235";; fP) RGB="235;235;255";; fK) RGB="200;200;255";;
		esac
	}
	# SP[id*24 + ligne*8 + colonne] : sprites deja colories (3 x 8 cases)
	local SP=() id=0 rows r c a2 b2 ra
	mk() {  # mk mode miroir(0/1) lignes... -> sprite numero id
		local m=$1 mir=$2 R=() l; shift 2
		for l in "$@"; do [ "$mir" = 1 ] && l=$(rev "$(printf '%-8s' "$l" | tr ' ' '.')"); R+=("$l"); done
		for ((r = 0; r < 3; r++)); do for ((c = 0; c < 8; c++)); do
			a2=${R[$((r * 2))]:$c:1}; b2=${R[$((r * 2 + 1))]:$c:1}; [ -z "$a2" ] && a2=.; [ -z "$b2" ] && b2=.
			if [ "$a2" != . ] && [ "$b2" != . ]; then pal $m $a2; ra=$RGB; pal $m $b2; SP[$((id * 24 + r * 8 + c))]=$'\033[38;2;'"$ra"$';48;2;'"${RGB}m▀"$'\033[0m'
			elif [ "$a2" != . ]; then pal $m $a2; SP[$((id * 24 + r * 8 + c))]=$'\033[38;2;'"${RGB}m▀"$'\033[0m'
			elif [ "$b2" != . ]; then pal $m $b2; SP[$((id * 24 + r * 8 + c))]=$'\033[38;2;'"${RGB}m▄"$'\033[0m'; fi
		done; done
		id=$((id + 1))
	}
	# 0-1 glouton droite, 2-3 glouton gauche, 4-5 en feu droite, 6-7 en feu gauche, 8-9 bug droite, 10-11 bug effraye gauche
	mk n 0 "${GO[@]}"; mk n 0 "${GC[@]}"; mk n 1 "${GO[@]}"; mk n 1 "${GC[@]}"
	mk d 0 "${GO[@]}"; mk d 0 "${GC[@]}"; mk d 1 "${GO[@]}"; mk d 1 "${GC[@]}"
	mk p 0 "${BG[@]}"; mk p 0 "${BH[@]}"; mk f 1 "${BG[@]}"; mk f 1 "${BH[@]}"
	local WL=$'\033[38;5;61m' BEAN=$'\033[38;5;130m'
	local TOPW BOTW; TOPW="${WL}╭$(rep ─ $IW)╮${N}"; BOTW="${WL}╰$(rep ─ $IW)╯${N}"
	local CL=()
	put_sp() {  # put_sp sprite colonne : pose le sprite dans les cases CL (couloir 3 x IW)
		local r c n
		for ((r = 0; r < 3; r++)); do for ((c = 0; c < 8; c++)); do
			n=$(($2 + c)); [ $n -ge 0 ] && [ $n -lt $IW ] || continue
			[ -n "${SP[$(($1 * 24 + r * 8 + c))]}" ] && CL[$((r * IW + n))]=${SP[$(($1 * 24 + r * 8 + c))]}
		done; done
	}
	base() {  # le couloir : les bits restants, le grain de cafe, ton temps deja devoile
		local r c ch
		CL=()
		for ((c = 0; c < IW; c++)); do
			if [ $c -gt $EAT ] && [ $((c % 3)) = 1 ]; then
				if [ $c = $CAFE ]; then CL[$((IW + c))]="${BEAN}●${N}"; else CL[$((IW + c))]="${D}$((c / 3 % 2))${N}"; fi
			fi
			if [ $c -lt $REVEAL ] && [ $c -ge $x0 ] && [ $c -lt $((x0 + wt)) ]; then
				for r in 0 1 2; do ch=${HALF[$r]:$((c - x0)):1}; [ "$ch" = " " ] || CL[$((r * IW + c))]="${Y}${ch}${N}"; done
			fi
		done
	}
	emit() {  # assemble l'image : murs, couloir, ligne de score
		local r c line f=("$TOPW")
		for ((r = 0; r < 3; r++)); do
			line="${WL}│${N}"
			for ((c = 0; c < IW; c++)); do line+="${CL[$((r * IW + c))]:- }"; done
			f+=("${line}${WL}│${N}")
		done
		f+=("$BOTW" "$(sp 20)${D}score${N} ${Y}${TOT}${N}${bonus}")
		FR+=("$(join "${f[@]}")")
	}
	FR=()
	# 1. il mange les bits vers la droite ; le bug le poursuit
	for ((x = -6, k = 0; x <= CAFE - 6; x += 1, k++)); do
		EAT=$((x + 5)); base; put_sp $((k % 2)) $x; put_sp $((8 + k % 2)) $((x - 9)); emit
	done
	# 2. il avale le grain de cafe : il devient orange feu (clignote) et se retourne ; le bug a peur
	g=$((CAFE - 15)); EAT=$CAFE
	for k in 0 1 2 3; do base; put_sp $((k % 2 ? 1 : 5)) $((CAFE - 6)); put_sp $((8 + k % 2)) $g; emit; done
	base; put_sp 6 $((CAFE - 6)); put_sp 10 $g; emit
	# 3. le bug effraye s'enfuit vers la gauche ; le glouton en feu le rattrape au bord
	px=$((CAFE - 6)); k=0
	while [ $((px - g)) -gt 6 ]; do
		[ $g -gt 0 ] && g=$((g - 1)); px=$((px - 1))
		base; put_sp $((10 + k % 2)) $g; put_sp $((6 + k % 2)) $px; emit; k=$((k + 1))
	done
	# 4. miam : +42
	bonus=" ${Y}+42${N}"
	for k in 0 1 0 1; do base; put_sp $((6 + k)) $px; CL[$((g + 2))]="${Y}+${N}"; CL[$((g + 3))]="${Y}4${N}"; CL[$((g + 4))]="${Y}2${N}"; emit; done
	# 5. il redevient jaune, se retourne et repart vers la droite : ton temps apparait derriere lui
	for ((k = 0; px < IW; k++)); do
		px=$((px + 2)); REVEAL=$px; [ $((px + 5)) -gt $EAT ] && EAT=$((px + 5)); base; put_sp $((k % 2)) $px; emit   # il finit les bits au passage
	done
	REVEAL=$IW; base; emit; emit; emit
	H=6; DELAY=0.09; LOOPS=1
}
a_blocs() {  # 8. blocs : les blocs tombent et ecrivent l'heure
	local F=("111101101101111" "010110010010111" "111001111100111" "111001111001111" "101101111001001"
		"111100111001111" "111100111101111" "111001010010010" "111101111101111" "111101111001111")
	local now sym=() cols=("$C" "$Y" "$D" "$M" "$G") k p y r j f line seg pat
	now=$(date +%H%M); sym=("${now:0:1}" "${now:1:1}" ":" "${now:2:1}" "${now:3:1}")
	local PAT=() bits i o l
	for ((j = 0; j < 5; j++)); do        # PAT[j*5+l] = ligne l du symbole j, en pixels
		for ((l = 0; l < 5; l++)); do
			o=""
			if [ "${sym[$j]}" = ":" ]; then [ $((l % 2)) = 1 ] && o="██" || o="  "
			else bits=${F[${sym[$j]}]:$((l * 3)):3}
				for ((i = 0; i < 3; i++)); do [ "${bits:$i:1}" = 1 ] && o+="██" || o+="  "; done
			fi
			PAT[$((j * 5 + l))]=$o
		done
	done
	# une couleur au hasard pour chaque bloc qui tombe (une ligne d'un chiffre = un bloc)
	local PAL=("$C" "$Y" "$M" "$G" "$R" $'\033[34m') PC=() col
	for ((i = 0; i < 25; i++)); do PC[$i]=${PAL[$((RANDOM % ${#PAL[@]}))]}; done
	FR=()
	for ((k = 0; k < 5; k++)); do          # symbole k
		for ((p = 4; p >= 0; p--)); do       # sa ligne p tombe (on construit de bas en haut)
			for ((y = 0; y <= p + 2; y++)); do # position de la ligne qui tombe
				f=()
				for ((r = 0; r < 7; r++)); do
					line=""
					for ((j = 0; j < 5; j++)); do
						[ "${sym[$j]}" = ":" ] && seg="  " || seg="      "; col=""
						if [ $j -lt $k ] && [ $r -ge 2 ]; then seg=${PAT[$((j * 5 + r - 2))]}; col=${PC[$((j * 5 + r - 2))]}
						elif [ $j = $k ]; then
							if [ $r -ge 2 ] && [ $((r - 2)) -gt $p ]; then seg=${PAT[$((j * 5 + r - 2))]}; col=${PC[$((j * 5 + r - 2))]}
							elif [ $r = $y ]; then seg=${PAT[$((j * 5 + p))]}; col=${PC[$((j * 5 + p))]}; fi
						fi
						line+="${col}${seg}${N} "
					done
					f+=("$line")
				done
				FR+=("$(join "${f[@]}")")
			done
		done
	done
	H=7; DELAY=0.025; LOOPS=1
}
halfbig() {  # halfbig texte : ecrit le texte en petits blocs -> HALF[0..2] (3 lignes), largeur wt
	local GL=("111101101101111" "010110010010111" "111001111100111" "111001111001111" "101101111001001"
		"111100111001111" "111100111101111" "111001010010010" "111101111101111" "111101111001111")
	local txt="$1" k r p ch BIG=() hi lo
	for ((r = 0; r < 5; r++)); do          # BIG[r] : 1 = pixel allume (police 3x5)
		BIG[$r]=""
		for ((k = 0; k < ${#txt}; k++)); do
			ch=${txt:$k:1}
			if [ "$ch" = h ]; then BIG[$r]+=$(echo "100100111101101" | cut -c$((r * 3 + 1))-$((r * 3 + 3)))
			else BIG[$r]+=${GL[$ch]:$((r * 3)):3}; fi
			[ $k -lt $((${#txt} - 1)) ] && BIG[$r]+="0"
		done
	done
	BIG[5]=$(rep 0 ${#BIG[0]})
	wt=${#BIG[0]}
	for ((k = 0; k < 3; k++)); do          # demi-blocs : 2 lignes de pixels par ligne d'ecran
		HALF[$k]=""
		for ((p = 0; p < wt; p++)); do
			hi=${BIG[$((k * 2))]:$p:1}; lo=${BIG[$((k * 2 + 1))]:$p:1}
			case "$hi$lo" in 11) HALF[$k]+="█";; 10) HALF[$k]+="▀";; 01) HALF[$k]+="▄";; *) HALF[$k]+=" ";; esac
		done
	done
}
a_matrix() {  # 9. pluie de code sans fin, ton temps du jour apparait au milieu
	local chars="01;{}()[]+=*<>ilx" off=() t j r c p head line f; FR=()
	local HALF=() wt x0
	halfbig "$TOT"; x0=$(((30 - wt) / 2))
	for ((j = 0; j < 15; j++)); do off+=($((RANDOM % 11))); done
	# images 0-11 : la pluie seule ; images 12-33 : la pluie + le temps (2 cycles de 11,
	# rejoues en boucle jusqu'a la prochaine actualisation)
	for ((t = 0; t < 34; t++)); do
		f=()
		for ((r = 0; r < 7; r++)); do
			line=""
			for ((p = 0; p < 30; p++)); do
				j=$((p / 2))
				if [ $t -ge 12 ] && [ $r -ge 2 ] && [ $r -le 4 ] && [ $p -ge $x0 ] && [ $p -lt $((x0 + wt)) ] \
					; then line+="${Y}${HALF[$((r - 2))]:$((p - x0)):1}${N}"
				elif [ $((p % 2)) = 1 ]; then line+=" "
				else
					head=$(((t + off[j]) % 11)); c=${chars:$((RANDOM % ${#chars})):1}
					if [ $r = $head ]; then line+="${G}${c}${N}"
					elif [ $r -lt $head ] && [ $r -ge $((head - 3)) ]; then line+="${D}${G}${c}${N}"
					else line+=" "; fi
				fi
			done
			f+=("$line")
		done
		FR+=("$(join "${f[@]}")")
	done
	H=7; DELAY=0.1; LOOPS=1; LOOPFROM=12
	UNTIL=$(( $(date +%s) + 57 - 10#$(date +%S) ))   # tourne jusqu'a ~3 s avant la minute suivante
	[ -n "$WIFI42_DEMO" ] && UNTIL=$(( $(date +%s) + 5 ))
}
a_fireworks() {  # 10. feu d'artifice (deux bouquets au-dela de 8h)
	local centers=(16) cl=("$Y" "$M" "$C" "$R") ci=0 c y e i col; FR=()
	[ $mins -ge 480 ] && centers=(9 23)
	local E1=("*") E2=(" \\|/ " "--*--" " /|\\ ")
	local E3=("*   *   *" "  \\ | /  " ".-- * --." "  / | \\  " "*   *   *")
	local F1=(".   '   ." "  .   .  " "'   .   '" "  '   '  ")
	local F2=("  .   .  " "         " "'       '")
	CW=34
	for c in "${centers[@]}"; do
		col=${cl[$((ci % 4))]}; ci=$((ci + 1))
		for ((y = 6; y >= 2; y--)); do cv_init 7; put $y $c "|"; [ $y -lt 6 ] && put $((y + 1)) $c "'"; FR+=("${Y}$(join "${CV[@]}")${N}"); done
		cv_init 7; put 2 $c "*"; FR+=("${col}$(join "${CV[@]}")${N}")
		cv_init 7; for i in 0 1 2; do put $((1 + i)) $((c - 2)) "${E2[$i]}"; done; FR+=("${col}$(join "${CV[@]}")${N}")
		cv_init 7; for i in 0 1 2 3 4; do put $i $((c - 4)) "${E3[$i]}"; done; FR+=("${col}$(join "${CV[@]}")${N}")
		cv_init 7; for i in 0 1 2 3; do put $((2 + i)) $((c - 4)) "${F1[$i]}"; done; FR+=("${col}$(join "${CV[@]}")${N}")
		cv_init 7; for i in 0 1 2; do put $((4 + i)) $((c - 4)) "${F2[$i]}"; done; FR+=("${D}${col}$(join "${CV[@]}")${N}")
	done
	# final : ton temps du jour en petits blocs, des etincelles scintillent autour
	local HALF=() wt x0 k sx sy tc
	halfbig "$TOT"; x0=$(((34 - wt) / 2))
	for ((k = 0; k < 8; k++)); do
		cv_init 7
		for ((i = 0; i < 6; i++)); do
			sx=$((RANDOM % 34)); sy=$((RANDOM % 7))
			{ [ $sy -ge 1 ] && [ $sy -le 5 ] && [ $sx -ge $((x0 - 1)) ] && [ $sx -le $((x0 + wt)) ]; } && continue
			[ $((RANDOM % 2)) = 0 ] && put $sy $sx "*" || put $sy $sx "."
		done
		[ $k = 7 ] && tc=$Y || tc=${cl[$((k % 4))]}
		FR+=("$(join "${D}${CV[0]}${N}" "${D}${CV[1]}${N}" \
			"${D}${CV[2]:0:$x0}${N}${tc}${HALF[0]}${N}${D}${CV[2]:$((x0 + wt))}${N}" \
			"${D}${CV[3]:0:$x0}${N}${tc}${HALF[1]}${N}${D}${CV[3]:$((x0 + wt))}${N}" \
			"${D}${CV[4]:0:$x0}${N}${tc}${HALF[2]}${N}${D}${CV[4]:$((x0 + wt))}${N}" \
			"${D}${CV[5]}${N}" "${D}${CV[6]}${N}")")
	done
	H=7; DELAY=0.15; LOOPS=1
}
a_pong() {  # 11. pong : echange de 3 a 11 coups (tirs directs ou a rebonds, vitesse au hasard), un joueur marque, ton temps s'affiche
	local w=26 x y dx dy=1 hits=0 V=0 c=0 SPD=2 NH=$((3 + RANDOM % 9)) lrow rrow scorer sc TOP k r
	local HALF=() wt x0
	halfbig "$TOT"; x0=$(((w - wt) / 2)); FR=()
	TOP="$(printf '  %-2d' $((mins / 60)))$(sp 9)${D}:${N}$(sp 9)$(printf '%2d' $((mins % 60)))"
	local BORD BL; BORD="${D}+$(rep - $w)+${N}"; printf -v BL '%*s' $w ''
	rf() {  # rf x_balle y_balle ligne_raquette_gauche ligne_raquette_droite (sans sous-processus)
		local r lp rp mid f=("$TOP" "$BORD")
		for ((r = 0; r < 3; r++)); do
			if [ "$1" = 0 ] && [ $r = "$2" ]; then lp="${Y}o${N}"; elif [ $r = "$3" ]; then lp="${C}|${N}"; else lp=" "; fi
			if [ "$1" = $((w + 1)) ] && [ $r = "$2" ]; then rp="${Y}o${N}"; elif [ $r = "$4" ]; then rp="${M}|${N}"; else rp=" "; fi
			if [ $r = "$2" ] && [ "$1" -ge 1 ] && [ "$1" -le $w ]; then mid="${BL:0:$(($1 - 1))}${Y}o${N}${BL:0:$((w - $1))}"; else mid=$BL; fi
			f+=("${lp}${mid}${rp}")
		done
		f+=("$BORD")
		FR+=("$(join "${f[@]}")")
	}
	shot() {  # nouveau tir au hasard : direct (tout droit) ou avec 1 a 3 rebonds sur les bords
		local nb=$((RANDOM % 5)); [ $nb -le 1 ] && nb=0 || nb=$((nb - 1))
		V=$((2 * nb)); c=0                        # V = deplacements verticaux sur la largeur du terrain
		SPD=$((1 + RANDOM % 3))                   # vitesse : 1 = rapide, 2 = moyen, 3 = lent (images par case)
		[ $((RANDOM % 2)) = 0 ] && dy=1 || dy=-1
		[ $y -le 0 ] && dy=1; [ $y -ge 2 ] && dy=-1
	}
	x=$((w / 2)); y=$((RANDOM % 3)); [ $((RANDOM % 2)) = 0 ] && dx=1 || dx=-1; shot
	while :; do
		lrow=1; rrow=1
		[ $x -le 5 ] && lrow=$y; [ $x -ge $((w - 4)) ] && rrow=$y
		if [ $hits -ge $NH ]; then   # ce coup-ci, la raquette visee rate la balle
			[ $dx -lt 0 ] && [ $x -le 5 ] && lrow=$(((y + 1) % 3))
			[ $dx -gt 0 ] && [ $x -ge $((w - 4)) ] && rrow=$(((y + 1) % 3))
		fi
		rf $x $y $lrow $rrow
		for ((k = 1; k < SPD; k++)); do FR+=("${FR[$((${#FR[@]} - 1))]}"); done
		if [ $x = 1 ] && [ $dx -lt 0 ]; then
			if [ $hits -ge $NH ]; then rf 0 $y $lrow $rrow; scorer=droite; break; fi
			hits=$((hits + 1)); dx=1; shot
		elif [ $x = $w ] && [ $dx -gt 0 ]; then
			if [ $hits -ge $NH ]; then rf $((w + 1)) $y $lrow $rrow; scorer=gauche; break; fi
			hits=$((hits + 1)); dx=-1; shot
		fi
		x=$((x + dx)); c=$((c + 1))
		if [ $V -gt 0 ] && [ $((c * V / w)) -gt $(((c - 1) * V / w)) ]; then   # la balle monte ou descend d'une ligne
			y=$((y + dy)); [ $y -ge 2 ] && dy=-1; [ $y -le 0 ] && dy=1
		fi
	done
	# le point est marque : "BUT !" du cote du gagnant, puis ton temps en petits blocs
	if [ $scorer = gauche ]; then sc=$C; TOP="  ${C}BUT !${N}"; else sc=$M; TOP="$(sp 22)${M}BUT !${N}"; fi
	for ((k = 0; k < 8; k++)); do
		f=("$([ $((k % 2)) = 0 ] && echo "$TOP" || echo "")" "${D}+$(rep - $w)+${N}")
		for ((r = 0; r < 3; r++)); do
			if [ $k -ge 2 ]; then f+=(" $(sp $x0)${sc}${HALF[$r]}${N}$(sp $((w - x0 - wt))) ")
			else f+=(" $(sp $w) "); fi
		done
		f+=("${D}+$(rep - $w)+${N}")
		FR+=("$(join "${f[@]}")")
	done
	FR+=("$(join "$TOP" "${D}+$(rep - $w)+${N}" " $(sp $x0)${sc}${HALF[0]}${N}" " $(sp $x0)${sc}${HALF[1]}${N}" " $(sp $x0)${sc}${HALF[2]}${N}" "${D}+$(rep - $w)+${N}")")
	H=6; DELAY=0.03; LOOPS=1
}
a_aquarium() {  # 12. aquarium : des poissons nagent, des bulles montent
	local t b1 b2 f; FR=(); CW=30
	for ((t = 0; t < 30; t++)); do
		cv_init 6
		put 0 0 "$(rep '~-' 15)"; CV[0]=${CV[0]:$((t % 2))}${CV[0]:0:$((t % 2))}
		put 5 0 "$(rep '.,' 15)"
		b1=$((4 - t % 5)); b2=$((4 - (t + 2) % 5))
		[ $b1 -ge 1 ] && put $b1 3 "o"; [ $b2 -ge 1 ] && put $b2 21 "."
		put 2 $((t - 3)) "><>"
		put 3 $((t / 2)) "><((o>"
		put 4 $((27 - t)) "<><"
		FR+=("$(join "${C}${CV[0]}${N}" "${CV[1]}" "${Y}${CV[2]}${N}" "${M}${CV[3]}${N}" "${C}${CV[4]}${N}" "${D}${Y}${CV[5]}${N}")")
	done
	H=6; DELAY=0.1; LOOPS=1
}
tglyph() {  # tglyph caractere : largeur puis les pieces (ordre de chute), cases "ligne,colonne"
	case "$1" in
		0) echo "4|5,0 5,1 5,2 5,3;1,0 2,0 3,0 4,0;1,3 2,3 3,3 4,3;0,0 0,1 0,2 0,3" ;;
		1) echo "4|5,0 5,1 5,2 5,3;2,1 3,1 4,1 4,2;0,2 1,2 2,2 3,2;0,0 0,1 1,0 1,1" ;;
		2) echo "4|5,0 5,1 5,2 5,3;2,0 2,1 3,0 4,0;1,2 1,3 2,2 2,3;0,0 0,1 0,2 0,3" ;;
		3) echo "4|5,0 5,1 5,2 5,3;1,3 2,3 3,3 4,3;2,1 2,2 3,1 3,2;0,0 0,1 0,2 0,3" ;;
		4) echo "4|3,2 3,3 4,3 5,3;0,0 1,0 2,0 2,1;0,3 1,3 2,2 2,3" ;;
		5) echo "4|5,0 5,1 5,2 5,3;2,3 3,2 3,3 4,3;1,0 2,0 2,1 2,2;0,0 0,1 0,2 0,3" ;;
		6) echo "4|5,0 5,1 5,2 5,3;1,0 2,0 3,0 4,0;3,1 3,2 3,3 4,3;0,0 0,1 0,2 0,3" ;;
		7) echo "4|2,2 3,2 4,2 5,2;2,3 3,3 4,3 5,3;1,0 1,1 1,2 1,3;0,0 0,1 0,2 0,3" ;;
		8) echo "4|5,0 5,1 5,2 5,3;1,0 2,0 3,0 4,0;1,3 2,3 3,3 4,3;2,1 2,2 3,1 3,2;0,0 0,1 0,2 0,3" ;;
		9) echo "4|5,0 5,1 5,2 5,3;1,3 2,3 3,3 4,3;1,0 2,0 2,1 2,2;0,0 0,1 0,2 0,3" ;;
		h) echo "3|2,2 3,2 4,2 5,2;3,0 3,1 4,0 5,0;0,0 1,0 2,0 2,1" ;;
	esac
}
a_tetromino() {  # 13. tetrominos : des tetrominos tombent un par un et construisent ton temps
	local PAL=("$C" "$Y" "$M" "$G" "$R" $'\033[34m') txt="$TOT" ng g ch d r c line f cell pc col
	local GW=() GP=() COLOR=() PCS=() PG=() k maxr fall FALLC=""
	ng=${#txt}; FR=()
	# chaque caractere : sa largeur et ses pieces (dans leur ordre de chute)
	local Q=() QG=() used=() left i
	for ((g = 0; g < ng; g++)); do
		d=$(tglyph "${txt:$g:1}"); GW[$g]=${d%%|*}
		IFS=';' read -r -a pc <<< "${d#*|}"
		for k in "${pc[@]}"; do Q+=("$k"); QG+=($g); done
	done
	# melange : a chaque fois un caractere au hasard donne sa prochaine piece
	# (l'ordre de chute de chaque caractere est garde, sinon une piece passerait a travers une autre)
	left=${#Q[@]}
	while [ $left -gt 0 ]; do
		g=$((RANDOM % ng))
		for ((i = 0; i < ${#Q[@]}; i++)); do      # la premiere piece pas encore tombee de ce caractere
			if [ "${QG[$i]}" = $g ] && [ -z "${used[$i]}" ]; then
				used[$i]=1; PCS+=("${Q[$i]}"); PG+=($g); left=$((left - 1)); break
			fi
		done
	done
	shot() {  # une image : cases posees (COLOR), piece qui tombe (FALL, couleur FALLC), 7 lignes
		local r c g line idx
		f=()
		for ((r = 0; r < 7; r++)); do
			line=""
			for ((g = 0; g < ng; g++)); do
				for ((c = 0; c < GW[g]; c++)); do
					idx=$((g * 100 + (r - 1) * 10 + c))
					if [ $r -ge 1 ] && [ -n "${COLOR[$idx]}" ]; then line+="${COLOR[$idx]}██${N}"
					else case "$FALL" in *" $g,$r,$c "*) line+="${FALLC}██${N}";; *) line+="  ";; esac; fi
				done
				[ $g -lt $((ng - 1)) ] && line+=" "
			done
			f+=("$line")
		done
		FR+=("$(join "${f[@]}")")
	}
	for ((k = 0; k < ${#PCS[@]}; k++)); do
		g=${PG[$k]}; col=${PAL[$((RANDOM % ${#PAL[@]}))]}; FALLC=$col
		maxr=0; for cell in ${PCS[$k]}; do r=${cell%,*}; [ $r -gt $maxr ] && maxr=$r; done
		for ((d = maxr + 1; d >= 0; d--)); do   # la piece descend d'une ligne par image
			FALL=" "
			for cell in ${PCS[$k]}; do r=${cell%,*}; c=${cell#*,}; FALL+="$g,$((r + 1 - d)),$c "; done
			shot
		done
		for cell in ${PCS[$k]}; do r=${cell%,*}; c=${cell#*,}; COLOR[$((g * 100 + r * 10 + c))]=$col; done
	done
	FALL=" "; shot
	H=7; DELAY=0.04; LOOPS=1
}
# ---------- moteur de pixels (2 pixels par case avec les demi-blocs, couleurs exactes) ----------
# PB[y*PW + x] = "r;g;b" (vide = transparent) ; les sprites sont precalcules en listes "dx,dy,rgb"
px_def() {  # px_def id fonction_palette miroir(0/1) lignes... : SPL[id] = pixels du sprite
	local id=$1 pf=$2 mir=$3 l y=0 x ch out="" w=0; shift 3
	for l in "$@"; do [ ${#l} -gt $w ] && w=${#l}; done
	for l in "$@"; do
		for ((x = 0; x < ${#l}; x++)); do
			ch=${l:$x:1}; [ "$ch" = . ] && continue
			$pf "$ch"; [ "$mir" = 1 ] && out+="$((w - 1 - x)),$y,$RGB " || out+="$x,$y,$RGB "
		done
		y=$((y + 1))
	done
	SPL[$id]=$out; SPW[$id]=$w
}
px_spr() {  # px_spr id x y : pose le sprite dans PB
	local e dx dy r X Y
	for e in ${SPL[$1]}; do
		dx=${e%%,*}; r=${e#*,}; dy=${r%%,*}; X=$(($2 + dx)); Y=$(($3 + dy))
		[ $X -ge 0 ] && [ $X -lt $PW ] && [ $Y -ge 0 ] && [ $Y -lt $PH ] && PB[$((Y * PW + X))]=${r#*,}
	done
}
px_tot() {  # px_tot x y rgb : ton temps (HALF) en pixels
	local r c ch
	for r in 0 1 2; do for ((c = 0; c < wt; c++)); do
		ch=${HALF[$r]:$c:1}
		case $ch in "▀") PB[$((($2 + r * 2) * PW + $1 + c))]=$3;; "▄") PB[$((($2 + r * 2 + 1) * PW + $1 + c))]=$3;;
			"█") PB[$((($2 + r * 2) * PW + $1 + c))]=$3; PB[$((($2 + r * 2 + 1) * PW + $1 + c))]=$3;; esac
	done; done
}
px_bg() {  # px_bg tableau : PB = copie du decor en gardant les positions ("${T[@]}" les renumeroterait)
	local i; eval 'PB=(); for i in "${!'$1'[@]}"; do PB[$i]=${'$1'[$i]}; done'
}
px_rows() {  # PB -> PXR (lignes d'ecran)
	local r c a b line
	PXR=()
	for ((r = 0; r < PH / 2; r++)); do
		line=""
		for ((c = 0; c < PW; c++)); do
			a=${PB[$((r * 2 * PW + c))]}; b=${PB[$(((r * 2 + 1) * PW + c))]}
			if [ -n "$a" ] && [ -n "$b" ]; then line+=$'\033[38;2;'"$a"$';48;2;'"${b}m▀"$'\033[0m'
			elif [ -n "$a" ]; then line+=$'\033[38;2;'"${a}m▀"$'\033[0m'
			elif [ -n "$b" ]; then line+=$'\033[38;2;'"${b}m▄"$'\033[0m'
			else line+=" "; fi
		done
		PXR+=("$line")
	done
}

# style ronin : palettes indigo (bleu) et cramoisi (rouge)
ron_pal_b() { case $1 in A) RGB="45;70;140";; a) RGB="28;42;95";; l) RGB="90;125;195";; H) RGB="40;62;125";; h) RGB="70;100;170";;
	K) RGB="35;45;70";; k) RGB="80;95;140";; S) RGB="235;220;185";; O) RGB="160;100;55";; b) RGB="110;65;35";; o) RGB="25;20;25";;
	L) RGB="215;225;240";; T) RGB="60;40;35";; g) RGB="190;160;80";; s) RGB="20;20;30";; esac; }
ron_pal_r() { case $1 in A) RGB="150;40;45";; a) RGB="95;22;30";; l) RGB="210;95;95";; H) RGB="130;35;40";; h) RGB="180;70;70";;
	K) RGB="45;30;35";; k) RGB="110;70;80";; *) ron_pal_b "$1";; esac; }
# decor commun des duels en pixel art : pleine lune blanche avec ses crateres, sol, herbes qui ondulent, petales
MOON="235;235;225" CRA="200;200;190" FLASH="255;255;255"
moon_bg() {  # remplit BGP (34 x 14)
	local x y i
	for ((y = 0; y < PH; y++)); do for ((x = 0; x < PW; x++)); do
		[ $(((x - 17) * (x - 17) + (y - 5) * (y - 5))) -le 22 ] && BGP[$((y * PW + x))]=$MOON
	done; done
	for i in "15 3" "18 4" "16 7" "19 7" "14 5"; do set -- $i; BGP[$(($2 * PW + $1))]=$CRA; done
	for ((x = 0; x < PW; x++)); do BGP[$((13 * PW + x))]="55;105;50"; done
}
moon_scene() {  # moon_scene t eclair(0/1) : PB = decor anime
	local i x
	px_bg BGP
	[ "$2" = 1 ] && for i in "${!PB[@]}"; do [ "${PB[$i]}" = $MOON ] || [ "${PB[$i]}" = $CRA ] && PB[$i]=$FLASH; done
	for ((x = 0; x < PW; x++)); do [ $(((x + $1) % 5)) = 0 ] && PB[$((12 * PW + x))]="85;150;70"; done
	for i in 0 1 2; do x=$(((30 - $1 * 2 + i * 11) % 34)); [ $x -lt 0 ] && x=$((x + 34)); PB[$(((((i * 4 + $1 / 2) % 11) + 1) * PW + x))]="235;160;195"; done
}
a_duel() {  # 14. duel de samourais : immobiles, ils s'elancent, se croisent... l'un s'ecroule
	local W=34 k t lx rx lose i petals pr pc
	# sprites (5 lignes) : g = samourai de gauche (regarde a droite), d = celui de droite
	local GS=("  ^" "  O" " /|\\==K" "  |" " / \\") DS=("    ^" "    O" "K==/|\\" "    |" "   / \\")
	local GR=("  ^" "  O" " /|\\==K" " /|" "/  \\") DR=("    ^" "    O" "K==/|\\" "    |\\" "   /  \\")
	local GB=("  ^" "  O" " /|\\" "  |B" " / \\B") DB=("   ^" "   O" "  /|\\" "  F|" " F/ \\")      # apres le coup, lame basse
	local KN=("" "  ^" "  O" " /|\\" " _/\\_") KD=("" "   ^" "   O" "  /|\\" " _/\\_")             # a genoux
	local FL=("" "" "" "" " K==K >-|-O") FD=("" "" "" "" " O-|-< K==K")                                # au sol
	sprite() {  # sprite colonne couleur(lettre) lignes... : pose un samourai dans le canevas
		# le katana ( = et - , ou B et F pour une lame basse \ et / ) est colorie a part (s = acier)
		local x=$1 cl=$2 r=0 l t; shift 2
		for l in "$@"; do
			if [ -n "$l" ]; then   # remplacements en bash (pas de sed : beaucoup plus rapide)
				t=${l//B/\\}; t=${t//F//}; t=${t//K/-}; put $r $x "$t"
				t=${l//[=BFK]/s}; t=${t//[^ s]/$cl}; put $((r + 7)) $x "$t"
			fi
			r=$((r + 1))
		done
	}
	shot() {  # canevas (7 lignes + 7 lignes de couleurs) -> image ; c = bleu ciel, r = rouge, y = jaune, p = violet, d = gris
		local r c line f=() k
		for ((r = 0; r < 7; r++)); do
			line=""
			for ((c = 0; c < W; c++)); do
				case "${CV[$((r + 7))]:$c:1}" in s) k=$'\033[1;37m';; c) k=$C;; r) k=$R;; y) k=$Y;; p) k=$M;; d) k=$D;; g) k=$G;; *) k="";; esac
				line+="${k}${CV[$r]:$c:1}${N}"
			done
			f+=("$line")
		done
		FR+=("$(join "${f[@]}")")
	}
	local GT=0 G1='\|/|\\|/||\|/\\||/|\|//|\||\|/\|/|\|' G2='|\|/||/\|\|/|\\|/|/\|\|/|\\|/||\|/'
	local T1=" ,  '   , |  '  ,   |  ,  '  |  ,  " T2="  ' ,  |   ,  '  , |   '  ,  |  ' ,"
	local GG; GG=$(rep g $W)
	ground() {  # hautes herbes qui ondulent au vent (2 lignes, vert), derriere les samourais
		local g t
		[ $((GT % 2)) = 0 ] && { g=$G1; t=$T1; } || { g=$G2; t=$T2; }
		g="$g$g"; t="$t$t"; put 5 0 "${g:0:$W}"; put 12 0 "$GG"
		put 4 0 "${t:0:$W}"; put 11 0 "$GG"
		GT=$((GT + 1))
	}
	local HALF=() wt
	halfbig "$TOT"
	overtime() {  # overtime colonne : ton temps en petits blocs (jaune), au-dessus de celui qui est tombe
		local r
		for r in 0 1 2; do put $((r + 1)) $1 "${HALF[$r]}"; put $((r + 8)) $1 "$(rep y $wt)"; done
	}
	FR=(); CW=$W; lose=$((RANDOM % 2))   # 0 : celui de gauche tombe, 1 : celui de droite
	# 1. face a face, immobiles ; des petales de cerisier passent entre eux
	petals=("0 14" "1 20" "2 11")
	for ((t = 0; t < 12; t++)); do
		cv_init 14; ground
		sprite 1 c "${GS[@]}"; sprite 26 r "${DS[@]}"
		for i in "${petals[@]}"; do
			read -r pr pc <<< "$i"; pr=$(((pr + t / 2) % 5)); pc=$((pc - t))
			[ $pc -ge 8 ] && [ $pc -le 25 ] && { put $pr $pc "*"; put $((pr + 7)) $pc "p"; }
		done
		shot
	done
	# 2. ils s'elancent en meme temps
	for ((k = 1; k <= 8; k++)); do
		lx=$((1 + k * 3)); rx=$((26 - k * 3))
		cv_init 14; ground
		if [ $k = 4 ]; then           # ils se croisent : l'eclair des lames
			put 2 6 "$(rep '=' 22)"; put 9 6 "$(rep y 22)"
			put 1 15 "\\"; put 3 16 "/"; put 8 15 "y"; put 10 16 "y"
		else
			if [ $k -lt 4 ]; then sprite $lx c "${GR[@]}"; sprite $rx r "${DR[@]}"
			else sprite $rx r "${DB[@]}"; sprite $lx c "${GB[@]}"; fi
		fi
		shot
	done
	# 3. dos a dos, immobiles... le temps s'arrete
	for ((t = 0; t < 8; t++)); do cv_init 14; ground; sprite 3 r "${DB[@]}"; sprite 25 c "${GB[@]}"; shot; done
	# 4. l'un des deux s'ecroule ; le vainqueur range son katana dans son fourreau
	local SG=("K==K" "K==K" "K=K" "KK" "K" "" "") SD=("K==K" "K==K" "K=K" "KK" "K" "" "")
	winner() {  # winner t : le vainqueur, lame basse puis rangement (la lame rentre dans le fourreau)
		local k=$(($1 - 3))
		if [ $1 -lt 3 ]; then
			[ $lose = 0 ] && sprite 3 r "${DB[@]}" || sprite 25 c "${GB[@]}"; return
		fi
		[ $k -gt 6 ] && k=6
		if [ $lose = 0 ]; then              # rouge, a gauche, regarde vers la gauche : fourreau a droite
			sprite 2 r "    ^" "    O" "   /|\\" "$(printf '%4s' "${SD[$k]}")|" "   / \\"
			[ $k = 5 ] && { put 3 5 "*"; put 10 5 "y"; }      # clic !
		else                                # bleu, a droite, regarde vers la droite
			sprite 25 c "  ^" "  O" " /|\\" "  |${SG[$k]}" " / \\"
			[ $k = 5 ] && { put 3 28 "*"; put 10 28 "y"; }
		fi
	}
	for ((t = 0; t < 14; t++)); do
		cv_init 14; ground
		winner $t
		if [ $lose = 0 ]; then              # le samourai de gauche (bleu) est maintenant a droite
			if [ $t -lt 3 ]; then sprite 25 c "${KN[@]}"; else sprite 22 c "${FL[@]}"; fi
			[ $t -ge 4 ] && overtime $((W - wt - 1))
		else
			if [ $t -lt 3 ]; then sprite 3 r "${KD[@]}"; else sprite 0 r "${FD[@]}"; fi
			[ $t -ge 4 ] && overtime 0
		fi
		shot
	done
	H=7; DELAY=0.15; LOOPS=1
}
a_akita() {  # 15. un akita en pixel art rapporte l'os, la main le lance, il revient en tirant ton temps
	local W=34 x k t s r i c HALF=() wt ox oy
	halfbig "$TOT"
	# pixel art 16 x 14 (2 pixels par case avec le demi-bloc) ; . = transparent
	# B contour  O roux  E interieur des oreilles  W creme  K noir  T creme de la queue  X os
	local P0=("..BB..........BB.." "..BEBB......BBEB.." "..BEEOBBBBBBOEEB.." "..BOOOOOOOOOOOOB.." "..BOOWWOOOOWWOOB.."
		"..BOWWWOOOOWWWOB.." "..BWKKWWWWWWKKWB.." "..BWWWWKKKKWWWWB.." "...BWWWWKKWWWWB..." "....BWWKWWKWWB...."
		".BB.BOWWWWWWOB...." "BOTBOOWWWWWWOOB..." "BOOBOOWWBBWWOOB..." ".BBWWBWWBBWWBWWB..")   # pattes arriere : cuisses rousses, pattes creme
	# de profil, en marche (2 positions de pattes) : PR* tourne vers la droite, PL* vers la gauche ; *O = avec l'os
	local PRA=("..........BB..BB.." ".........BEOBBEOB." ".........BOOOOOOB." "..BB....BOOOOOOOOB" ".BOTB...BOOOKOOWWB" ".BOOB...BOOOOOWWWK" "..BBBBBBBOOOOWWWWB" "..BOOOOOOOOOWWWBB." "..BOOOOOOOOOWWB..." "..BOOOOOOOOOWB...." "..BOWWWWWWWWWB...." "..BOBOB...BOBOB..." "..BOBOB...BOBOB..." "..BWBWB...BWBWB...")
	local PRB=("..........BB..BB.." ".........BEOBBEOB." ".........BOOOOOOB." "..BB....BOOOOOOOOB" ".BOTB...BOOOKOOWWB" ".BOOB...BOOOOOWWWK" "..BBBBBBBOOOOWWWWB" "..BOOOOOOOOOWWWBB." "..BOOOOOOOOOWWB..." "..BOOOOOOOOOWB...." "..BOWWWWWWWWWB...." "...BOB....BOB....." "..BOBOB..BOBOB...." ".BWB.BWB.BWB.BWB..")
	local PROA=("..........BB..BB.." ".........BEOBBEOB." ".........BOOOOOOB." "..BB....BOOOOOOOOB" ".BOTB...BOOOKOOWWB" ".BOOB...BOOOOOWWWK" "..BBBBBBBOOOOWWWWB" "..BOOOOOOOOOWWWXXX" "..BOOOOOOOOOWWXXXX" "..BOOOOOOOOOWB...." "..BOWWWWWWWWWB...." "..BOBOB...BOBOB..." "..BOBOB...BOBOB..." "..BWBWB...BWBWB...")
	local PROB=("..........BB..BB.." ".........BEOBBEOB." ".........BOOOOOOB." "..BB....BOOOOOOOOB" ".BOTB...BOOOKOOWWB" ".BOOB...BOOOOOWWWK" "..BBBBBBBOOOOWWWWB" "..BOOOOOOOOOWWWXXX" "..BOOOOOOOOOWWXXXX" "..BOOOOOOOOOWB...." "..BOWWWWWWWWWB...." "...BOB....BOB....." "..BOBOB..BOBOB...." ".BWB.BWB.BWB.BWB..")
	local PLA=("..BB..BB.........." ".BOEBBOEB........." ".BOOOOOOB........." "BOOOOOOOOB....BB.." "BWWOOKOOOB...BTOB." "KWWWOOOOOB...BOOB." "BWWWWOOOOBBBBBBB.." ".BBWWWOOOOOOOOOB.." "...BWWOOOOOOOOOB.." "....BWOOOOOOOOOB.." "....BWWWWWWWWWOB.." "...BOBOB...BOBOB.." "...BOBOB...BOBOB.." "...BWBWB...BWBWB..")
	local PLB=("..BB..BB.........." ".BOEBBOEB........." ".BOOOOOOB........." "BOOOOOOOOB....BB.." "BWWOOKOOOB...BTOB." "KWWWOOOOOB...BOOB." "BWWWWOOOOBBBBBBB.." ".BBWWWOOOOOOOOOB.." "...BWWOOOOOOOOOB.." "....BWOOOOOOOOOB.." "....BWWWWWWWWWOB.." ".....BOB....BOB..." "....BOBOB..BOBOB.." "..BWB.BWB.BWB.BWB.")
	local PLOA=("..BB..BB.........." ".BOEBBOEB........." ".BOOOOOOB........." "BOOOOOOOOB....BB.." "BWWOOKOOOB...BTOB." "KWWWOOOOOB...BOOB." "BWWWWOOOOBBBBBBB.." "XXXWWWOOOOOOOOOB.." "XXXXWWOOOOOOOOOB.." "....BWOOOOOOOOOB.." "....BWWWWWWWWWOB.." "...BOBOB...BOBOB.." "...BOBOB...BOBOB.." "...BWBWB...BWBWB..")
	local PLOB=("..BB..BB.........." ".BOEBBOEB........." ".BOOOOOOB........." "BOOOOOOOOB....BB.." "BWWOOKOOOB...BTOB." "KWWWOOOOOB...BOOB." "BWWWWOOOOBBBBBBB.." "XXXWWWOOOOOOOOOB.." "XXXXWWOOOOOOOOOB.." "....BWOOOOOOOOOB.." "....BWWWWWWWWWOB.." ".....BOB....BOB..." "....BOBOB..BOBOB.." "..BWB.BWB.BWB.BWB.")
	rgb() { case $1 in B) RGB="70;40;20";; O) RGB="225;125;45";; E) RGB="150;80;40";; W) RGB="255;238;220";;
		K) RGB="25;20;20";; T) RGB="250;215;180";; X) RGB="235;235;235";; esac; }
	# les variantes : avec l'os dans la gueule, et la queue levee
	sprite() {  # sprite os(0/1) queue(0/1) -> PX (14 lignes de 18 pixels), de face
		case $1 in
			rA) PX=("${PRA[@]}"); return;; rB) PX=("${PRB[@]}"); return;; roA) PX=("${PROA[@]}"); return;; roB) PX=("${PROB[@]}"); return;;
			lA) PX=("${PLA[@]}"); return;; lB) PX=("${PLB[@]}"); return;; loA) PX=("${PLOA[@]}"); return;; loB) PX=("${PLOB[@]}"); return;;
		esac
		PX=("${P0[@]}")
		if [ "$2" = 1 ]; then   # queue levee d'un cran
			PX[9]=".BB.${PX[9]:4}"; PX[10]="BOTB${PX[10]:4}"; PX[11]="BOO${PX[11]:3}"; PX[12]=".BB${PX[12]:3}"; PX[13]="..${PX[13]:2}"
		fi
		if [ "$1" = 1 ]; then   # l'os en travers de la gueule
			PX[8]="${PX[8]:0:1}X${PX[8]:2:14}X${PX[8]:16}"; PX[9]="${PX[9]:0:1}XXXXXXXXXXXXXXXX${PX[9]:17}"
			PX[10]="${PX[10]:0:1}X${PX[10]:2:14}X${PX[10]:16}"
		fi
	}
	# DC[r*18+c] : la case (ligne r de l'ecran, colonne c du chien) deja coloriee, vide si transparente
	cells() {  # cells os queue : prepare DC pour cette variante
		local r c a b ra
		sprite "$1" "$2"; DC=()
		for ((r = 0; r < 7; r++)); do
			for ((c = 0; c < 18; c++)); do
				a=${PX[$((r * 2))]:$c:1}; b=${PX[$((r * 2 + 1))]:$c:1}
				if [ "$a" != . ] && [ "$b" != . ]; then rgb $a; ra=$RGB; rgb $b; DC[$((r * 18 + c))]=$'\033[38;2;'"$ra"$';48;2;'"${RGB}m▀"$'\033[0m'
				elif [ "$a" != . ]; then rgb $a; DC[$((r * 18 + c))]=$'\033[38;2;'"${RGB}m▀"$'\033[0m'
				elif [ "$b" != . ]; then rgb $b; DC[$((r * 18 + c))]=$'\033[38;2;'"${RGB}m▄"$'\033[0m'; fi
			done
		done
	}
	# les 12 variantes, calculees une seule fois : V[variante*126 + case]
	#   0-3 de face (os*2+queue) ; 4-7 profil droite (os*2+pas) ; 8-11 profil gauche (os*2+pas)
	local V=() DC=() o q i n=0 v
	for v in "0 0" "0 1" "1 0" "1 1" rA rB roA roB lA lB loA loB; do
		cells $v
		for i in "${!DC[@]}"; do V[$((n * 126 + i))]=${DC[$i]}; done
		n=$((n + 1))
	done
	cvput() {  # cvput ligne colonne texte couleur : decor en texte (main, os, corde, ton temps)
		local i ch
		for ((i = 0; i < ${#3}; i++)); do
			ch=${3:$i:1}; [ "$ch" = " " ] && continue
			put $1 $(($2 + i)) "$ch"; put $(($1 + 7)) $(($2 + i)) "$4"
		done
	}
	# la main et l'os en pixel art, dans un calque de pixels LP[y*W + x] (sous le chien)
	# main : C manche, c poignet, S peau, s ombre, o contour ; os : W blanc casse, g ombre
	local HB=("..........." "..........." "..........." "..........." "......oo..." ".....oSSo.." "CCCcoSSSSoo" "CCCcSSSSSSS" "CCCcSsSSSSo" "CCCcoSsSso." ".....oooo..")   # basse, paume ouverte
	local HH=(".....oSo..." "....oSSSo.." "....oSSSSo." "...oSSSSSo." "CCCcSsSSSo." "CCCcSSSsSo." "CCCcoSSSo.." ".....ooo...")                               # levee, pour lancer
	local BN=("WW....WW" "WWWWWWWW" "WWggggWW" "gg....gg")
	lrgb() { case $1 in C) RGB="70;110;180";; c) RGB="45;75;130";; S) RGB="240;195;155";; s) RGB="205;150;115";; o) RGB="150;100;75";;
		W) RGB="245;240;225";; g) RGB="185;180;165";; esac; }
	local LP=()
	lay() {  # lay x y lignes... : pose un dessin dans le calque
		local x=$1 y=$2 l r=0 c ch; shift 2
		for l in "$@"; do
			for ((c = 0; c < ${#l}; c++)); do
				ch=${l:$c:1}; [ "$ch" = . ] && continue
				[ $((x + c)) -ge 0 ] && [ $((x + c)) -lt $W ] && [ $((y + r)) -ge 0 ] && [ $((y + r)) -lt 14 ] && { lrgb $ch; LP[$(((y + r) * W + x + c))]=$RGB; }
			done
			r=$((r + 1))
		done
	}
	hand() { [ "$1" = haut ] && lay 0 0 "${HH[@]}" || lay 0 0 "${HB[@]}"; }   # hand haut|bas : la main, au bord gauche
	bone() { lay $1 $2 "${BN[@]}"; }                                          # bone x y : l'os (en pixels)
	local BLANK; BLANK=$(sp $W)
	scene() { LP=(); CW=$W; CV=("$BLANK" "$BLANK" "$BLANK" "$BLANK" "$BLANK" "$BLANK" "$BLANK" "$BLANK" "$BLANK" "$BLANK" "$BLANK" "$BLANK" "$BLANK" "$BLANK"); }
	shot() {  # shot x variante : le decor, puis le chien par-dessus a la colonne x
		local r c line f=() k d ta tb base=$(($2 * 126))
		for ((r = 0; r < 7; r++)); do
			line=""
			for ((c = 0; c < W; c++)); do
				d=$((c - $1))
				if [ $d -ge 0 ] && [ $d -lt 18 ] && [ -n "${V[$((base + r * 18 + d))]}" ]; then line+="${V[$((base + r * 18 + d))]}"; continue; fi
				# le calque de pixels (main, os), sous le chien
				ta=${LP[$((r * 2 * W + c))]}; tb=${LP[$(((r * 2 + 1) * W + c))]}
				if [ -n "$ta" ] && [ -n "$tb" ]; then line+=$'\033[38;2;'"$ta"$';48;2;'"${tb}m▀"$'\033[0m'; continue
				elif [ -n "$ta" ]; then line+=$'\033[38;2;'"${ta}m▀"$'\033[0m'; continue
				elif [ -n "$tb" ]; then line+=$'\033[38;2;'"${tb}m▄"$'\033[0m'; continue; fi
				case "${CV[$((r + 7))]:$c:1}" in b) k=$'\033[1;37m';; t) k=$Y;; d) k=$D;; *) k="";; esac
				line+="${k}${CV[$r]:$c:1}${N}"
			done
			f+=("$line")
		done
		FR+=("$(join "${f[@]}")")
	}
	FR=()
	# 1. il arrive par la droite, de profil, l'os dans la gueule
	for ((x = 34, k = 0; x >= 7; x -= 2, k++)); do scene; hand bas; shot $x $((10 + k % 2)); done
	# 2. il s'assoit face a nous, pose l'os, la main le prend
	scene; hand bas; bone 3 9; shot 8 0                                   # l'os, pose devant la main
	scene; hand bas; bone 4 3; shot 8 1                                   # la main le prend
	# 3. la main se leve et lance l'os hors champ, a droite
	scene; hand haut; bone 3 0; shot 8 0                                  # elle le leve
	for i in "1 8" "0 12" "0 16" "0 20" "1 24" "3 28" "6 32"; do   # l'os vole en arc et sort a droite
		read -r oy ox <<< "$i"; scene; hand haut; bone $ox $oy; shot 8 $((ox % 2))
	done
	# 4. il part le chercher de profil, hors champ
	for ((x = 8, k = 0; x <= W; x += 3, k++)); do scene; shot $x $((4 + k % 2)); done
	scene; shot 99 0; scene; shot 99 0
	# 5. il revient a reculons, de profil, en tirant l'os... attache par une corde a ton temps
	for ((s = W, k = 0; s >= 0; s -= 2, k++)); do
		scene; cvput 4 $((s + 17)) "--" d
		for r in 0 1 2; do cvput $((r + 3)) $((s + 19)) "${HALF[$r]}" t; done
		shot $s $((6 + k % 2))
	done
	# 6. arrive, il s'assoit face a nous et remue la queue
	for t in 0 1 0 1 0 1 0; do
		scene; cvput 4 17 "--" d
		for r in 0 1 2; do cvput $((r + 3)) 19 "${HALF[$r]}" t; done
		shot 0 $((2 + t))
	done
	H=7; DELAY=0.12; LOOPS=1
}
a_duel_px() {  # 16. duel de samourais en pixel art, sous la pleine lune
	local PW=34 PH=14 PB=() PXR=() SPL=() SPW=() HALF=() wt t k lx rx lose i x y wx px ff
	halfbig "$TOT"
	# poses (18 x 14), tournees vers la droite, style ronin : longs cheveux et chignon (K, k), visage pale (S),
	# kimono en nuances d'une seule couleur (A, ombre a, reflet l), ceinture nouee (O, b), hakama evase et plisse (H, h),
	# sandales (o) ; katana : poignee T, garde g, lame L ; fourreau s
	local ST=("....kKK..........." "...KKKKk.........." "..KKSSK..........." "..KKSS............" "..K.lAl..........." "..aAlAAAa........." ".aAAAAAAAa........" ".aaAbOOAaSTg......" ".aaHHHHHHa..LL...." "..HhHHhHH.....LL.." "..HhHHhHHH......LL" ".HHhHHHhHH........" ".HHhH..hHH........" "..oo....oo........")
	local RU=(".......kKK........" "......KKKKk......." ".....KKKSS........" "...KKK.SS........." "......lAl........." ".....aAlAAa......." "....aAAAAAAa......" "LLLLgTSAbOOAa....." "....aaHHHHHHa....." "....HhHHhHHHh....." "...HHhHHHhHHHH...." "..HHh......hHHH..." ".HH...........HH.." ".oo...........oo..")
	local SL=("....kKK..........." "...KKKKk.........." "..KKSSK..........." "..KKSS............" "..K.lAl..........." "..aAlAAAa........." ".aAAAAAAAa........" ".aaAbOOAaSTgLLLLLL" ".aaHHHHHHa........" "..HhHHhHH........." "..HhHHhHHH........" ".HHhHHHhHH........" ".HHhH..hHH........" "..oo....oo........")
	local KN=(".................." ".................." ".................." "....kKK..........." "...KKKKk.........." "..KKSSK..........." "..KKSS............" "..K.lAl..........." "..aAlAAAa........." ".aAAAAAAAa........" ".aaAbOOAaa........" ".aHHHHHHHH........" ".HhHHhHHHHH......." "..oo...TgLLLLLLL..")
	local FA=(".................." ".................." ".................." ".................." ".................." ".................." ".................." ".................." ".................." ".................." ".................." "kKKK.aAAAbOAHHhHH." "KKSSlAAAbOOHHhHHoo" "......TgLLLLLLL...")
	local SH=("....kKK..........." "...KKKKk.........." "..KKSSK..........." "..KKSS............" "..K.lAl..........." "..aAlAAAa........." ".aAAAAAAAa........" ".aaAbOOAgT........" ".saHHHHHHa........" "s.HhHHhHH........." "..HhHHhHHH........" ".HHhHHHhHH........" ".HHhH..hHH........" "..oo....oo........")
	local S2=("${SL[@]}") S3=("${SL[@]}"); S2[7]=".aaAbOOAaSTgLLL..."; S3[7]=".aaAbOOAaSTg......"   # la lame rentre dans le fourreau
	# ids : bleu (gauche, vers la droite) 0-7, rouge (droite, vers la gauche) 10-17
	px_def 0 ron_pal_b 0 "${ST[@]}"; px_def 1 ron_pal_b 0 "${RU[@]}"; px_def 2 ron_pal_b 0 "${SL[@]}"
	px_def 3 ron_pal_b 0 "${KN[@]}"; px_def 4 ron_pal_b 0 "${FA[@]}"; px_def 5 ron_pal_b 0 "${SH[@]}"
	px_def 6 ron_pal_b 0 "${S2[@]}"; px_def 7 ron_pal_b 0 "${S3[@]}"
	px_def 10 ron_pal_r 1 "${ST[@]}"; px_def 11 ron_pal_r 1 "${RU[@]}"; px_def 12 ron_pal_r 1 "${SL[@]}"
	px_def 13 ron_pal_r 1 "${KN[@]}"; px_def 14 ron_pal_r 1 "${FA[@]}"; px_def 15 ron_pal_r 1 "${SH[@]}"
	px_def 16 ron_pal_r 1 "${S2[@]}"; px_def 17 ron_pal_r 1 "${S3[@]}"
	local BGP=(); moon_bg
	shot() { px_rows; FR+=("$(join "${PXR[@]}")"); }
	FR=(); lose=$((RANDOM % 2))
	# 1. face a face, immobiles
	for ((t = 0; t < 12; t++)); do moon_scene $t 0; px_spr 0 -1 0; px_spr 10 17 0; shot; done   # pointes des lames face a face
	# 2. ils s'elancent
	for ((k = 1; k <= 8; k++)); do lx=$((-1 + k * 18 / 8)); rx=$((17 - k * 18 / 8)); moon_scene $((12 + k)) 0; px_spr 1 $lx 0; px_spr 11 $rx 0; shot; done
	# 3. l'eclair : la lune eclate de blanc, un trait de lumiere
	moon_scene 21 1; for ((x = 0; x < PW; x++)); do PB[$((7 * PW + x))]=$FLASH; done; px_spr 2 17 0; px_spr 12 -1 0; shot
	# 4. dos a dos, immobiles
	for ((t = 22; t < 28; t++)); do moon_scene $t 0; px_spr 2 17 0; px_spr 12 -1 0; shot; done
	# 5. le perdant (au hasard) tombe a genoux, puis s'ecroule ; ton temps au-dessus de lui ; le vainqueur rengaine
	if [ $lose = 0 ]; then ff=0; wx=-1; px=17; else ff=10; wx=17; px=-1; fi   # ff = sprites du perdant
	local wf=$((10 - ff)) tx
	[ $px -gt 8 ] && tx=$((PW - wt - 1)) || tx=1   # ton temps au-dessus du vaincu
	for t in 28 29 30; do moon_scene $t 0; px_spr $((wf + 2)) $wx 0; px_spr $((ff + 3)) $px 0; shot; done
	for t in 31 32; do moon_scene $t 0; px_spr $((wf + 2)) $wx 0; px_spr $((ff + 4)) $px 0; shot; done
	for ((t = 33; t < 45; t++)); do
		moon_scene $t 0
		case $t in 33|34|35|36) k=2;; 37) k=6;; 38) k=7;; *) k=5;; esac; px_spr $((wf + k)) $wx 0   # la lame rentre peu a peu
		[ $t = 39 ] && PB[$((7 * PW + wx + (wf == 0 ? 8 : 9)))]="250;220;80"      # clic du fourreau
		px_spr $((ff + 4)) $px 0
		[ $t -ge 34 ] && px_tot $tx 3 "245;200;60"
		shot
	done
	H=7; DELAY=0.13; LOOPS=1
}
a_duel_img() {  # 17. duel avec ton image (wifi42_image.txt, cree par wifi42_image.py), sous la pleine lune
	local f="$DIR/wifi42_image.txt"
	[ -r "$f" ] || { H=99; FR=(); return; }                 # pas d'image : l'animation ne tient pas, on passe
	local PW=34 PH=14 PB=() PXR=() SPL=() SPW=() HALF=() wt l y x e c out0="" out1="" IW=0 t k lose wf ff wx px tx BGP=()
	halfbig "$TOT"
	# l'image (vers la droite) et sa copie miroir recoloree en rouge (rouge et bleu echanges)
	local ROWS=(); while IFS= read -r l; do ROWS+=("$l"); done < "$f"
	set -- ${ROWS[0]}; IW=$#
	for ((y = 0; y < ${#ROWS[@]}; y++)); do
		set -- ${ROWS[$y]}
		for ((x = 0; x < IW; x++)); do
			eval "c=\${$((x + 1))}"; [ "$c" = "......" ] && continue
			out0+="$x,$y,$((16#${c:0:2}));$((16#${c:2:2}));$((16#${c:4:2})) "
			out1+="$((IW - 1 - x)),$y,$((16#${c:4:2}));$((16#${c:2:2}));$((16#${c:0:2})) "
		done
	done
	SPL[0]=$out0; SPL[1]=$out1                                 # 0 = bleu (gauche), 1 = rouge (droite)
	tilt() {  # tilt id x penche(0..) sens(-1/1) enfonce : il bascule et s'enfonce dans le sol
		local e dx dy r X Y
		for e in ${SPL[$1]}; do
			dx=${e%%,*}; r=${e#*,}; dy=${r%%,*}
			X=$(($2 + dx + $4 * (13 - dy) * $3 / 6)); Y=$((dy + $5))
			[ $X -ge 0 ] && [ $X -lt $PW ] && [ $Y -ge 0 ] && [ $Y -lt 13 ] && PB[$((Y * PW + X))]=${r#*,}
		done
	}
	moon_bg
	shot() { px_rows; FR+=("$(join "${PXR[@]}")"); }
	FR=(); lose=$((RANDOM % 2))
	local LX=1 RX=$((PW - IW - 1))
	# 1. face a face
	for ((t = 0; t < 12; t++)); do moon_scene $t 0; px_spr 0 $LX 0; px_spr 1 $RX 0; shot; done
	# 2. ils foncent l'un vers l'autre et se croisent
	for ((k = 1; k <= 8; k++)); do moon_scene $((12 + k)) 0; px_spr 0 $((LX + k * (RX - LX) / 8)) 0; px_spr 1 $((RX - k * (RX - LX) / 8)) 0; shot; done
	# 3. l'eclair
	moon_scene 21 1; for ((x = 0; x < PW; x++)); do PB[$((7 * PW + x))]=$FLASH; done; px_spr 0 $RX 0; px_spr 1 $LX 0; shot
	# 4. dos a dos
	for ((t = 22; t < 28; t++)); do moon_scene $t 0; px_spr 0 $RX 0; px_spr 1 $LX 0; shot; done
	# 5. le perdant (au hasard) bascule et s'enfonce ; ton temps au-dessus de lui
	if [ $lose = 0 ]; then ff=0; px=$RX; wf=1; wx=$LX; k=1; tx=$((PW - wt - 1)); else ff=1; px=$LX; wf=0; wx=$RX; k=-1; tx=1; fi
	local P=0 D=0
	for ((t = 28; t < 44; t++)); do
		moon_scene $t 0; px_spr $wf $wx 0
		[ $P -lt 4 ] && P=$((P + 1)) || { [ $D -lt 8 ] && D=$((D + 2)); }
		tilt $ff $px $P $k $D
		[ $t -ge 34 ] && px_tot $tx 1 "245;200;60"
		shot
	done
	H=7; DELAY=0.13; LOOPS=1
}
ANIMS=(a_rocket a_coffee a_snail a_boat a_slot a_cat
	a_glouton a_blocs a_matrix a_fireworks a_pong a_aquarium a_tetromino a_duel a_akita a_duel_px a_duel_img)

# ---------- 3. jouer l'animation a droite des lignes qu'elle recouvre ----------
ROW=2
fits() {  # prepare l'animation $1 et dit si elle tient a l'ecran
	local line r w=18
	LOOPFROM=0; UNTIL=0
	${ANIMS[$1]}
	[ $((ROW + H + 1)) -le "$ROWS" ] || return 1
	# largeur maxi des images : on retire les couleurs en un seul passage, puis on compte en bash (sans sous-processus)
	while IFS= read -r line; do [ ${#line} -gt $w ] && w=${#line}; done <<< "$(printf '%s\n' "${FR[@]}" | sed $'s/\033\\[[0-9;]*m//g')"
	COL=0
	for ((r = ROW; r <= ROW + H + 1; r++)); do [ "${RW[$r]:-0}" -gt $COL ] && COL=${RW[$r]}; done
	COL=$((COL + 4))
	[ $((COL + w)) -le "$COLS" ]
}
NA=${#ANIMS[@]}
[ -n "$WIFI42_DEMO" ] && [ "$1" -gt "$NA" ] && exit 3
if [[ "$1" =~ ^[0-9]+$ ]] && [ "$1" -ge 1 ] && [ "$1" -le "$NA" ]; then start=$(($1 - 1)); else start=$((RANDOM % NA)); fi
ok=0
for ((k = 0; k < NA; k++)); do
	n=$(((start + k) % NA))
	if fits $n; then ok=1; break; fi
	[[ "$1" =~ ^[0-9]+$ ]] && [ "$1" -ge 1 ] && [ "$1" -le "$NA" ] && break
done
if [ $ok = 1 ]; then
	draw() {
		local i=0 line
		while IFS= read -r line; do
			printf '\033[%d;%dH%s\033[K' $((ROW + i)) $COL "$line"; i=$((i + 1))
		done <<< "$1"
		while [ $i -lt $H ]; do printf '\033[%d;%dH\033[K' $((ROW + i)) $COL; i=$((i + 1)); done
	}
	printf '\033[%d;%dH%s\033[K' $((ROW + H + 1)) $COL "${G}${TOT}${N} / 8h00$([ -n "$WIFI42_DEMO" ] && printf '   %sdemo %d/%d%s' "$D" "$1" "$NA" "$N")"
	i0=0; loop=0
	# LOOPS passages ; puis, si UNTIL est fixe, on rejoue depuis LOOPFROM jusqu'a cette heure
	while [ $loop -lt "$LOOPS" ] || [ "$(date +%s)" -lt "$UNTIL" ]; do
		for ((fi = i0; fi < ${#FR[@]}; fi++)); do draw "${FR[$fi]}"; sleep "$DELAY"; done
		i0=$LOOPFROM; loop=$((loop + 1))
	done
fi
[ -z "$WIFI42_LIVE" ] && printf '\033[%d;%dH\033[?25h' "$nlines" $(( ${RW[$nlines]:-0} + 1 ))
