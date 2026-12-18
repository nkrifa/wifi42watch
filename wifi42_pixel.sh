# wifi42_pixel.sh : animations en pixel art, chaque sujet en 4 styles.
# Charge par wifi42_watch.sh, qui fournit : sp, rep, join, halfbig, px_spr, px_tot, px_rows, px_bg, TOT, mins.
#
# Styles :  g = glouton (couleurs vives et plates, contour noir, arene encadree avec titre et score)
#           a = akita   (couleurs naturelles, ombres simples, contour brun)
#           l = lune    (nuit : lune et etoiles, couleurs au clair de lune)
#           r = realiste (ciel de crepuscule tramé, collines, reflets et ombres automatiques)
#
# Les sprites sont des lignes de lettres : "." transparent, "o" contour, une MAJUSCULE = une matiere
# (couleur donnee par la fonction mat du sujet), sa minuscule = la meme matiere dans l'ombre.

LOWER=abcdefghijklmnopqrstuvwxyz UPPER=ABCDEFGHIJKLMNOPQRSTUVWXYZ

# ---------- le moteur de style ----------
px_run() {  # px_run style sujet : prepare le style et joue le sujet (variables locales a l'animation)
	local STY PW PH GY PB=() BGP=() BGDENSE="" SPL=() SPW=() HALF=() wt PXR=() RK=() RS=() TOTC TITLE="" SCORE="" GTOP GBOT WL
	sty_init "$1"; "sub_$2"
	H=7; LOOPS=1
}
sty_init() {
	STY=$1; FR=()
	if [ "$STY" = g ]; then PW=32; PH=10; else PW=34; PH=14; fi
	GY=$((PH - 1))
	case $STY in g) TOTC="255;220;0";; a) TOTC="245;200;60";; l) TOTC="240;230;170";; r) TOTC="255;210;90";; esac
	WL=$'\033[38;5;61m'; GBOT="${WL}╰$(rep ─ "$PW")╯${N}"; SCORE=$TOT
	halfbig "$TOT"
}
clamp3() {  # clamp3 r g b -> RGB
	local r=$1 g=$2 b=$3
	[ $r -lt 0 ] && r=0; [ $g -lt 0 ] && g=0; [ $b -lt 0 ] && b=0
	[ $r -gt 255 ] && r=255; [ $g -gt 255 ] && g=255; [ $b -gt 255 ] && b=255
	RGB="$r;$g;$b"
}
sty_col() {  # sty_col "r;g;b" ombre(0/1) lumiere(-1/0/1) -> RGB selon le style
	local r=${1%%;*} t=${1#*;} g b m
	g=${t%%;*}; b=${t#*;}
	case $STY in
		g) m=$(((r + g + b) / 3)); r=$((m + (r - m) * 13 / 10)); g=$((m + (g - m) * 13 / 10)); b=$((m + (b - m) * 13 / 10))
			[ "$2" = 1 ] && { r=$((r * 80 / 100)); g=$((g * 80 / 100)); b=$((b * 80 / 100)); };;
		a) [ "$2" = 1 ] && { r=$((r * 65 / 100)); g=$((g * 65 / 100)); b=$((b * 65 / 100)); };;
		l) [ "$2" = 1 ] && { r=$((r * 65 / 100)); g=$((g * 65 / 100)); b=$((b * 65 / 100)); }
			r=$((r * 62 / 100)); g=$((g * 72 / 100)); b=$((b * 85 / 100 + 30));;
		r) [ "$2" = 1 ] && { r=$((r * 60 / 100)); g=$((g * 60 / 100)); b=$((b * 60 / 100)); }
			case "$3" in
				1) r=$((r + (255 - r) * 22 / 100)); g=$((g + (255 - g) * 22 / 100)); b=$((b + (255 - b) * 22 / 100));;
				-1) r=$((r * 78 / 100)); g=$((g * 78 / 100)); b=$((b * 78 / 100));;
			esac;;
	esac
	clamp3 $r $g $b
}
sty_out() { case $STY in g) RGB="0;0;0";; a) RGB="50;35;30";; l) RGB="10;12;28";; r) RGB="35;25;25";; esac; }
sty_mat() {  # sty_mat lettre [lumiere] -> RGB (matiere du sujet, au style)
	local ch=$1 pre sh=0 up=$1
	[ "$ch" = o ] && { sty_out; return; }
	pre=${LOWER%%"$ch"*}
	if [ ${#pre} -lt 26 ]; then sh=1; up=${UPPER:${#pre}:1}; fi
	mat "$up"; sty_col "$RGB" $sh "${2:-0}"
}
sty_def() {  # sty_def id miroir(0/1) lignes... : SPL[id] = pixels du sprite, au style
	local id=$1 mir=$2 L=() l y x ch w=0 out="" a b lit; shift 2
	L=("$@")
	for l in "${L[@]}"; do [ ${#l} -gt $w ] && w=${#l}; done
	for ((y = 0; y < ${#L[@]}; y++)); do
		for ((x = 0; x < ${#L[$y]}; x++)); do
			ch=${L[$y]:$x:1}; [ "$ch" = . ] && continue
			lit=0
			if [ "$STY" = r ] && [ "$ch" != o ]; then   # reflet en haut des matieres, ombre en bas
				a=.; b=.; [ $y -gt 0 ] && a=${L[$((y - 1))]:$x:1}; b=${L[$((y + 1))]:$x:1}
				[ -z "$a" ] && a=.; [ -z "$b" ] && b=.
				if [ "$a" = . ] || [ "$a" = o ]; then lit=1; elif [ "$b" = . ] || [ "$b" = o ]; then lit=-1; fi
			fi
			sty_mat "$ch" $lit
			[ "$mir" = 1 ] && out+="$((w - 1 - x)),$y,$RGB " || out+="$x,$y,$RGB "
		done
	done
	SPL[$id]=$out; SPW[$id]=$w
}
rot() {  # rot cw|ccw lignes... -> ROT (sprite tourne d'un quart de tour)
	local d=$1 L=() h w r c line; shift; L=("$@"); h=${#L[@]}; w=${#L[0]}; ROT=()
	for ((r = 0; r < w; r++)); do
		line=""
		for ((c = 0; c < h; c++)); do
			if [ "$d" = cw ]; then line+=${L[$((h - 1 - c))]:$r:1}; else line+=${L[$c]:$((w - 1 - r)):1}; fi
		done
		ROT+=("$line")
	done
}
lerp3() {  # lerp3 "r;g;b" "r;g;b" t(0-100) -> RGB
	local a=$1 b=$2 t=$3 r1 g1 b1 r2 g2 b2 x
	r1=${a%%;*}; x=${a#*;}; g1=${x%%;*}; b1=${x#*;}
	r2=${b%%;*}; x=${b#*;}; g2=${x%%;*}; b2=${x#*;}
	[ $t -gt 100 ] && t=100
	clamp3 $((r1 + (r2 - r1) * t / 100)) $((g1 + (g2 - g1) * t / 100)) $((b1 + (b2 - b1) * t / 100))
}
sty_bg() {  # sty_bg dehors|eau|terrain lettre_du_sol : le decor -> BGP
	local kind=$1 gl=$2 x y t c1 c2 h i sx sy
	BGP=(); BGDENSE=""
	case $kind in
	dehors)
		if [ "$STY" = l ]; then   # etoiles et lune
			for i in "3 1" "9 3" "14 0" "21 2" "25 4" "6 5" "11 6" "18 5" "1 8"; do
				sx=${i% *}; sy=${i#* }; [ $sy -lt $((GY - 3)) ] && [ $sx -lt $PW ] && BGP[$((sy * PW + sx))]="180;180;215"
			done
			for ((y = 0; y < 6; y++)); do for ((x = PW - 9; x < PW; x++)); do
				[ $(((x - PW + 5) * (x - PW + 5) + (y - 2) * (y - 2))) -le 5 ] && BGP[$((y * PW + x))]="235;235;215"
			done; done
			BGP[$((2 * PW + PW - 6))]="200;200;185"
		elif [ "$STY" = r ]; then   # crepuscule en degrade tramé, collines au loin
			for ((y = 0; y < GY; y++)); do
				t=$((y * 100 / GY)); lerp3 "30;22;70" "240;140;90" $t; c1=$RGB; lerp3 "30;22;70" "240;140;90" $((t + 7)); c2=$RGB
				for ((x = 0; x < PW; x++)); do [ $(((x + y) % 2)) = 0 ] && BGP[$((y * PW + x))]=$c1 || BGP[$((y * PW + x))]=$c2; done
			done
			for ((x = 0; x < PW; x++)); do
				h=$((1 + (x * 5 % 7) / 3)); [ $((x % 11)) = 0 ] && h=$((h + 1))
				for ((y = GY - h; y < GY; y++)); do BGP[$((y * PW + x))]="70;45;85"; done
			done
			BGDENSE=1
		fi;;
	eau)
		for ((y = 0; y < GY; y++)); do
			t=$((y * 100 / GY))
			case $STY in
				g) c1="10;35;110"; c2=$c1;;
				a) lerp3 "40;110;190" "25;70;140" $t; c1=$RGB; c2=$c1;;
				l) c1="12;24;60"; c2="16;30;72";;
				r) lerp3 "70;150;210" "15;50;110" $t; c1=$RGB; lerp3 "70;150;210" "15;50;110" $((t + 8)); c2=$RGB;;
			esac
			for ((x = 0; x < PW; x++)); do
				if [ "$STY" = l ]; then [ $(((x + y / 2) % 9)) -lt 2 ] && BGP[$((y * PW + x))]=$c2 || BGP[$((y * PW + x))]=$c1   # rayons de lune
				else [ $(((x + y) % 2)) = 0 ] && BGP[$((y * PW + x))]=$c1 || BGP[$((y * PW + x))]=$c2; fi
			done
		done
		BGDENSE=1;;
	terrain)
		for ((y = 0; y < PH; y++)); do
			case $STY in g) c1="0;0;0"; c2=$c1;; a) c1="25;95;55"; c2=$c1;; l) c1="14;22;42"; c2="18;27;50";;
				r) t=$(((y - PH / 2) * (y - PH / 2) * 100 / (PH * PH / 4))); lerp3 "40;130;75" "15;60;35" $t; c1=$RGB; lerp3 "40;130;75" "15;60;35" $((t + 10)); c2=$RGB;; esac
			for ((x = 0; x < PW; x++)); do [ $(((x + y) % 2)) = 0 ] && BGP[$((y * PW + x))]=$c1 || BGP[$((y * PW + x))]=$c2; done
		done
		BGDENSE=1; return;;
	esac
	for ((x = 0; x < PW; x++)); do   # le sol
		[ "$STY" = r ] && sty_mat "$gl" $((x % 2 ? -1 : 0)) || sty_mat "$gl"
		BGP[$((GY * PW + x))]=$RGB
	done
}
sty_frame() { if [ -n "$BGDENSE" ]; then PB=("${BGP[@]}"); else px_bg BGP; fi; }   # nouvelle image : le decor
sty_set() { [ $1 -ge 0 ] && [ $1 -lt $PW ] && [ $2 -ge 0 ] && [ $2 -lt $PH ] && PB[$(($2 * PW + $1))]=$3; }   # sty_set x y rgb
sty_tot() {  # sty_tot x y rgb [col_min col_max] : ton temps en pixels, eventuellement coupe a gauche/droite
	local r c ch X lo=${4:--99} hi=${5:-999}
	for r in 0 1 2; do for ((c = 0; c < wt; c++)); do
		X=$(($1 + c)); [ $X -lt $lo ] || [ $X -gt $hi ] && continue
		ch=${HALF[$r]:$c:1}
		case $ch in "▀") sty_set $X $(($2 + r * 2)) "$3";; "▄") sty_set $X $(($2 + r * 2 + 1)) "$3";;
			"█") sty_set $X $(($2 + r * 2)) "$3"; sty_set $X $(($2 + r * 2 + 1)) "$3";; esac
	done; done
}
sty_shear() {  # sty_shear id x y penche sens(-1/1) enfonce : bascule (le haut part de cote) et s'enfonce
	local e dx dy r h=${SPW[$1]}
	for e in ${SPL[$1]}; do
		dx=${e%%,*}; r=${e#*,}; dy=${r%%,*}
		sty_set $(($2 + dx + $5 * (9 - dy) * $4 / 6)) $(($3 + dy + $6)) "${r#*,}"
	done
}
sty_vshear() {  # sty_vshear id x y penche enfonce : l'avant (droite) plonge le premier
	local e dx dy r w=${SPW[$1]}
	for e in ${SPL[$1]}; do
		dx=${e%%,*}; r=${e#*,}; dy=${r%%,*}
		sty_set $(($2 + dx)) $(($3 + dy + $5 + $4 * dx / w)) "${r#*,}"
	done
}
sty_rows() {  # PB -> PXR ; avec un decor plein, une ligne inchangee depuis l'image precedente est reprise telle quelle
	local r c a b line key n=$((2 * PW))
	[ -z "$BGDENSE" ] && { px_rows; return; }
	for ((r = 0; r < PH / 2; r++)); do
		key="${PB[*]:$((r * n)):$n}"
		if [ "$key" = "${RK[$r]}" ]; then PXR[$r]=${RS[$r]}; continue; fi
		line=""
		for ((c = 0; c < PW; c++)); do
			a=${PB[$((r * n + c))]}; b=${PB[$((r * n + PW + c))]}
			if [ -n "$a" ] && [ -n "$b" ]; then line+=$'\033[38;2;'"$a"$';48;2;'"${b}m▀"$'\033[0m'
			elif [ -n "$a" ]; then line+=$'\033[38;2;'"${a}m▀"$'\033[0m'
			elif [ -n "$b" ]; then line+=$'\033[38;2;'"${b}m▄"$'\033[0m'
			else line+=" "; fi
		done
		RK[$r]=$key; RS[$r]=$line; PXR[$r]=$line
	done
}
sty_shot() {  # l'image -> FR (avec le cadre en style glouton)
	local r f=() left right mid
	sty_rows
	if [ "$STY" = g ]; then
		left="─ $TITLE "; right=" $SCORE ─"; mid=$((PW - ${#left} - ${#right}))
		f=("${WL}╭─ ${N}${Y}${TITLE}${N} ${WL}$(rep ─ $mid)${N} ${SCORE} ${WL}─╮${N}")
		for ((r = 0; r < PH / 2; r++)); do f+=("${WL}│${N}${PXR[$r]}${WL}│${N}"); done
		f+=("$GBOT")
	else f=("${PXR[@]}"); fi
	FR+=("$(join "${f[@]}")")
}

# ---------- 1. fusee : decolle, sort par le haut, repasse a l'horizontale en devoilant ton temps ----------
sub_rocket() {
	mat() { case $1 in W) RGB="235;235;240";; R) RGB="215;55;55";; B) RGB="90;170;235";; Y) RGB="250;220;70";; F) RGB="245;130;40";;
		D) RGB="110;110;118";; G) RGB="185;185;190";; esac; }
	TITLE="FUSEE"; DELAY=0.08
	sty_def 0 0 "...o..." "..oRo.." "..RRr.." ".oWWwo." ".oWBwo." ".oWWwo." ".oWWwo." "oRWWwRo" "oR...Ro"
	sty_def 1 0 ".YYY." "..F.."
	sty_def 2 0 ".FYF." ".YFY." "..F.."
	sty_def 3 0 "RR........" ".oWWWWWwo." ".oWBWWWwRR" ".oWWWWWwo." "RR........"
	sty_def 4 0 ".Y" "YF" ".Y"
	sty_def 5 0 "Y." "FY" "Y."
	sty_def 6 0 ".GG." "GGgG" ".gg."
	sty_bg dehors D
	local x=$((PW / 2 - 3)) y=$((GY - 9)) t k hx ty=$(((PH - 6) / 2)) tx=$(((PW - wt) / 2))
	for ((t = 0; t < 6; t++)); do   # sur le pas de tir, la fumee
		sty_frame; px_spr 6 $((x - 4 - t % 2)) $((GY - 3)); px_spr 6 $((x + 7 + t % 2)) $((GY - 3))
		px_spr 0 $x $y; px_spr $((1 + t % 2)) $((x + 1)) $((y + 9)); sty_shot
	done
	for ((k = 0; y > -14; k++)); do   # decollage, de plus en plus vite
		y=$((y - 1 - k / 4)); sty_frame
		px_spr 6 $((x - 4 - k)) $((GY - 3)); px_spr 6 $((x + 7 + k)) $((GY - 3))
		px_spr 0 $x $y; px_spr $((1 + k % 2)) $((x + 1)) $((y + 9)); sty_shot
	done
	sty_frame; sty_shot; sty_frame; sty_shot
	for ((hx = -12; hx <= PW + 2; hx += 2)); do   # elle repasse a l'horizontale ; ton temps apparait derriere elle
		sty_frame; sty_tot $tx $ty "$TOTC" -99 $((hx - 1))
		px_spr 3 $hx $((ty + 1)); px_spr $((4 + (hx + 20) / 2 % 2)) $((hx - 2)) $((ty + 2)); sty_shot
	done
	for ((t = 0; t < 6; t++)); do sty_frame; sty_tot $tx $ty "$TOTC"; sty_set $((tx - 2 + t * 3 % (wt + 4))) $((ty - 1)) "255;255;255"; sty_shot; done
}

# ---------- 2. mug : la vapeur, il tremble, se fissure, se fend en deux sur ton temps, les moities tombent ----------
sub_mug() {
	mat() { case $1 in W) RGB="235;235;230";; R) RGB="210;60;60";; C) RGB="115;62;30";; T) RGB="150;95;55";; S) RGB="190;190;198";; K) RGB="40;30;30";; esac; }
	TITLE="MUG"; DELAY=0.12
	local M=(".oooooooo.." ".oCCcCCCo.." ".oWWWWWWooo" ".oRRRRRRo.o" ".oWWWWWWo.o" ".oWWWWWwooo" "..oWWWWwo.." "...oooooo..")
	local CC=(5 5 6 5 4 5 6 5) LM=() RM=() r c
	sty_def 0 0 "${M[@]}"
	for ((r = 0; r < 8; r++)); do c=${CC[$r]}; LM+=("${M[$r]:0:$c}"); RM+=("$(rep . $((c + 1)))${M[$r]:$((c + 1))}"); done
	sty_def 1 0 "${LM[@]}"; sty_def 2 0 "${RM[@]}"
	rot ccw "${LM[@]}"; sty_def 3 0 "${ROT[@]}"            # moitie gauche couchee
	local RR=(); for ((r = 0; r < 8; r++)); do RR+=("${M[$r]:$((CC[$r] + 1))}"); done
	rot cw "${RR[@]}"; sty_def 4 0 "${ROT[@]}"            # moitie droite couchee
	sty_bg dehors T
	local mx=$(((PW - 11) / 2)) my=$((GY - 8)) t k g ty=$((GY - 7)) tx=$(((PW - wt) / 2)) o
	sty_mat S; local ST=$RGB; sty_mat K; local KR=$RGB; sty_mat C; local CF=$RGB
	steam() { local i; for i in 0 1 2; do sty_set $((mx + 3 + i * 2 + ($1 + i) % 2)) $((my - 1 - i % 2 - $1 % 2)) "$ST"; done; }
	for ((t = 0; t < 6; t++)); do sty_frame; steam $t; px_spr 0 $mx $my; sty_shot; done            # la vapeur monte
	for o in 1 -1 1 -1 1 -1; do sty_frame; px_spr 0 $((mx + o)) $my; sty_shot; done                 # il tremble
	for ((k = 0; k < 8; k++)); do                                                                     # la fissure descend
		sty_frame; o=$(((k % 2) * 2 - 1)); px_spr 0 $((mx + o)) $my
		for ((r = 0; r <= k; r++)); do sty_set $((mx + o + CC[$r])) $((my + r)) "$KR"; done
		sty_shot
	done
	for ((g = 1; g <= 9; g++)); do                                                                    # il se fend : ton temps entre les moities
		sty_frame; sty_tot $tx $ty "$TOTC" $((mx + 5 - g)) $((mx + 5 + g)); px_spr 1 $((mx - g)) $my; px_spr 2 $((mx + g)) $my; sty_shot
	done
	for k in 1 2 3; do sty_frame; sty_tot $tx $ty "$TOTC"; sty_shear 1 $((mx - 9)) $my $k -1 0; sty_shear 2 $((mx + 9)) $my $k 1 0; sty_shot; done
	for ((k = 0; k < 9; k++)); do                                                                     # couchees ; le cafe s'etale
		sty_frame; sty_tot $tx $ty "$TOTC"; px_spr 3 0 $((GY - 5)); px_spr 4 $((PW - 8)) $((GY - 5))
		for ((c = PW / 2 - k; c <= PW / 2 + k; c++)); do sty_set $c $((GY - 1)) "$CF"; done
		sty_shot
	done
}

# ---------- 3. escargot : sort a droite, revient en deroulant ton temps derriere lui ----------
sub_snail() {
	mat() { case $1 in S) RGB="205;125;60";; B) RGB="150;205;110";; G) RGB="80;160;70";; L) RGB="200;225;235";; esac; }
	TITLE="ESCARGOT"; DELAY=0.08
	local S1=("...ooo...." "..oSsSo.o." ".oSsSsSo.o" ".oSSsSSoBo" "oBBBBBBBBo" ".oooooooo.")
	local S2=("...ooo....." "..oSsSo..o." ".oSsSsSo.o." ".oSSsSSooBo" "oBBBBBBBBBo" ".ooooooooo.")
	sty_def 0 0 "${S1[@]}"; sty_def 1 0 "${S2[@]}"; sty_def 2 1 "${S1[@]}"; sty_def 3 1 "${S2[@]}"
	sty_bg dehors G
	local x k c y=$((GY - 6)) ty=$((GY - 8)) tx=$(((PW - wt) / 2))
	sty_mat L; local SL=$RGB
	for ((x = -10, k = 0; x <= PW; x += 2, k++)); do sty_frame; px_spr $((k % 2)) $x $y; sty_shot; done            # il sort a droite
	sty_frame; sty_shot
	for ((x = PW, k = 0; x >= -11; x -= 2, k++)); do                                                                # il revient et deroule ton temps
		sty_frame
		for ((c = x + 10; c < PW; c++)); do sty_set $c $((GY - 1)) "$SL"; done
		sty_tot $tx $ty "$TOTC" $((x + 10)) 999; px_spr $((2 + k % 2)) $x $y; sty_shot
	done
	for k in 1 2 3; do sty_frame; for ((c = 0; c < PW; c++)); do sty_set $c $((GY - 1)) "$SL"; done; sty_tot $tx $ty "$TOTC"; sty_shot; done
}

# ---------- 4. voilier : heurte un iceberg, le mat casse, il coule par l'avant, la voile ressort avec ton temps ----------
sub_boat() {
	mat() { case $1 in W) RGB="245;245;240";; C) RGB="240;225;190";; M) RGB="125;85;45";; R) RGB="220;50;50";; D) RGB="195;145;85";;
		H) RGB="170;45;40";; G) RGB="240;240;232";; I) RGB="230;245;255";; A) RGB="40;110;190";;
		L) RGB="150;200;240";; B) RGB="205;230;255";; K) RGB="60;40;40";; F) RGB="240;248;255";; E) RGB="90;160;220";; N) RGB="18;52;110";; esac; }
	TITLE="VOILIER"; DELAY=0.12
	local HULL=("oDDDDDDDDDDDDDDDo" "oGGGGGGGGGGGGGGGo" ".oHHHHHHHHHHHHHo." "..ohhhhhhhhhhho..")
	sty_def 0 0 "........MRr......" ".......WM.C......" "......WwM.CC....." ".....WWwM.CCc...." "....WWWwM.CCCc..." "...WWWWwM.CCCCc.." "${HULL[@]}"
	sty_def 1 0 "................." "................." "................." "................." "................." "........M........" "${HULL[@]}"
	sty_def 2 0 "..WWWWwwCCc" "MMMMMMMMMMR"
	sty_def 3 0 "....o..." "...oIo.." "..oIIio." "..oIIIio" ".oIIIiio" ".oIIIIio" "oIIiIIIo" "oIIIIiIo"
	sty_bg dehors A
	local x k t y=$((GY - 12)) ix=$((PW - 9)) ty=$(((PH - 6) / 2)) tx=$(((PW - wt) / 2)) sy c r
	sty_mat A; local WA=$RGB; sty_mat a; local WD=$RGB; sty_mat L; local WV=$RGB; sty_mat B; local BU=$RGB; sty_mat W; local SA=$RGB; sty_mat M; local MA=$RGB
	local SF=$((GY - 2))   # ligne de la surface
	[ "$STY" = g ] && { y=$((GY - 9)); SF=$GY; }   # arene basse : la surface est la derniere ligne
	sty_mat F; local WF=$RGB; sty_mat N; local WN=$RGB
	sty_mat E; local WE=$RGB
	waves() {  # des rouleaux de 2 pixels qui avancent vers la gauche, ecume a l'avant, reflets dessous
		local x p r1=$(((SF - 2) * PW)) r2=$(((SF - 1) * PW)) r3=$((SF * PW)) r4=$(((SF + 1) * PW)) all=$2
		for ((x = 0; x < PW; x++)); do
			p=$(((x + $1) % 12))
			case $p in   # colonne du rouleau, de haut en bas : 2 pixels au-dessus de la surface, puis la surface
				1) PB[$((r2 + x))]=$WF; PB[$((r3 + x))]=$WE;;
				2) PB[$((r1 + x))]=$WF; PB[$((r2 + x))]=$WE; PB[$((r3 + x))]=$WE;;
				3) PB[$((r1 + x))]=$WF; PB[$((r2 + x))]=$WV; PB[$((r3 + x))]=$WE;;
				4) PB[$((r1 + x))]=$WV; PB[$((r2 + x))]=$WE; PB[$((r3 + x))]=$WA;;
				5) PB[$((r2 + x))]=$WE; PB[$((r3 + x))]=$WA;;
				6 | 7) PB[$((r2 + x))]=$WA; PB[$((r3 + x))]=$WA;;
				*) if [ -n "$all" ]; then [ $(((x + $1 / 2) % 5)) = 0 ] && PB[$((r3 + x))]=$WE || PB[$((r3 + x))]=$WA
					else PB[$((r3 + x))]=$WA; fi;;
			esac
			[ $SF -lt $GY ] || continue
			[ $(((x - $1 + 96) % 9)) -lt 2 ] && PB[$((r4 + x))]=$WE || PB[$((r4 + x))]=$WD   # reflets sous la surface
		done
		[ $((SF + 1)) -lt $GY ] && for ((x = GY * PW; x < PH * PW; x++)); do PB[$x]=$WN; done
	}
	back() { waves $1 1; px_spr 3 $ix $((GY - 7)); }   # la mer derriere le bateau, et l'iceberg
	front() { waves $1; }                              # devant : les rouleaux passent devant la coque
	for ((x = -8, t = 0; x <= ix - 14; x++, t++)); do sty_frame; back $t; px_spr 0 $x $((y + t / 2 % 2)); front $t; sty_shot; done   # il avance
	sty_frame; for ((c = 0; c < PW * PH; c++)); do PB[$c]="255;255;255"; done; sty_shot                                                     # CRAC !
	x=$((ix - 14))
	for t in 0 1 2; do sty_frame; back $t; px_spr 1 $x $y; px_spr 2 $((x - 3 - t * 2)) $((y + 3 + t * 2)); front $t; sty_shot; done   # le mat tombe
	for ((k = 1; k <= 6; k++)); do sty_frame; back $k; sty_vshear 1 $x $y $k 0; px_spr 2 $((x - 7)) $((GY - 3)); front $k; sty_shot; done   # l'avant plonge
	for ((k = 1; k <= 9; k++)); do                                                                                               # il coule
		sty_frame; back $k; sty_vshear 1 $x $y 6 $k; front $k
		sty_set $((x + 10)) $((GY - 2 - k % 3)) "$BU"; sty_set $((x + 6)) $((GY - 3 - (k + 1) % 3)) "$BU"; sty_shot
	done
	sail() {  # la voile avec ton temps, son mat a gauche ; $1 = ligne du haut
		local r c
		for ((r = $1 - 1; r < $1 + 8; r++)); do sty_set $((tx - 2)) $r "$MA"; done
		for ((r = $1; r < $1 + 8; r++)); do for ((c = tx - 1; c < tx + wt + 1; c++)); do sty_set $c $r "$SA"; done; done
		sty_mat K; sty_tot $tx $(($1 + 1)) "$RGB"
	}
	for ((sy = GY + 1; sy >= ty - 1; sy--)); do sty_frame; back $sy; sail $sy; front $sy; sty_shot; done    # la voile ressort avec ton temps
	for t in 1 2 3 4 5; do sty_frame; back $t; sail $((ty - 1)); front $t; sty_shot; done
}

# ---------- 5. machine a sous : guirlande, levier, rouleaux qui s'arretent ; pieces au-dela de 8h ----------
sub_slot() {
	mat() { case $1 in Y) RGB="240;200;60";; R) RGB="190;40;50";; K) RGB="25;25;25";; W) RGB="240;240;240";; G) RGB="70;170;70";;
		D) RGB="165;165;170";; C) RGB="250;210;60";; F) RGB="90;30;40";; esac; }
	TITLE="CASINO"; DELAY=0.1
	local MB=(".ooooooooooooo." ".oYyYyYyYyYyYo." ".oRRRRRRRRRRRo." ".oR.........Ro." ".oR.........Ro." ".oR.........Ro." ".oRRRRRRRRRRRo." ".oRRrrrrrrrRRo." "ooooooooooooooo")
	sty_def 0 0 "${MB[@]}"
	local MB2=("${MB[@]}"); MB2[1]=".oyYyYyYyYyYyo."; sty_def 1 0 "${MB2[@]}"
	sty_def 10 0 "WWG" "WGW" "RWR"; sty_def 11 0 "RRR" "WWR" "WRW"; sty_def 12 0 "WYW" "YYY" "YWY"; sty_def 13 0 "WWW" "KKK" "WWW"   # cerise, 7, cloche, barre
	sty_def 5 0 "CC" "cC"
	sty_bg dehors F
	local x=1 y=$((GY - 9)) t k r1 r2 r3 f1 f2 f3 jack=0 tx=$((PW - wt)) ty=$((GY - 7)) lv=0 n
	sty_mat D; local LD=$RGB; sty_mat R; local LR=$RGB
	[ "${mins:-0}" -ge 480 ] && jack=1
	if [ $jack = 1 ]; then f1=11; f2=11; f3=11; else f1=$((10 + RANDOM % 4)); f2=$((10 + (f1 - 9) % 4)); f3=$((10 + (f2 - 9) % 4)); fi
	lever() { local i; if [ "$1" = 0 ]; then for i in 1 2 3 4; do sty_set $((x + 15)) $((y + i)) "$LD"; done; sty_set $((x + 15)) $y "$LR"
		else sty_set $((x + 15)) $((y + 4)) "$LD"; sty_set $((x + 15)) $((y + 5)) "$LR"; fi; }
	reels() { px_spr $1 $((x + 3)) $((y + 3)); px_spr $2 $((x + 6)) $((y + 3)); px_spr $3 $((x + 9)) $((y + 3)); }
	for t in 0 1 2 3; do sty_frame; px_spr $((t % 2)) $x $y; reels 11 12 13; lever 0; sty_shot; done                 # la guirlande clignote
	for t in 0 1; do sty_frame; px_spr $((t % 2)) $x $y; reels 11 12 13; lever 1; sty_shot; done                      # on tire le levier
	for ((t = 0; t < 22; t++)); do                                                                                      # les rouleaux tournent, s'arretent un par un
		r1=$((10 + RANDOM % 4)); r2=$((10 + RANDOM % 4)); r3=$((10 + RANDOM % 4))
		[ $t -ge 10 ] && r1=$f1; [ $t -ge 15 ] && r2=$f2; [ $t -ge 20 ] && r3=$f3
		sty_frame; px_spr $((t % 2)) $x $y; reels $r1 $r2 $r3; lever 0; sty_shot
	done
	for ((t = 0; t < 12; t++)); do                                                                                      # ton temps ; les pieces si jackpot
		sty_frame; px_spr $((t % 2)) $x $y; reels $f1 $f2 $f3; lever 0
		{ [ $((t % 4)) -lt 3 ] || [ $t -ge 8 ]; } && sty_tot $tx $ty "$TOTC"   # il clignote, puis reste affiche
		if [ $jack = 1 ]; then for ((n = 0; n <= t && n < 6; n++)); do px_spr 5 $((x + 3 + n * 2)) $((y + 8 + (t - n) / 2 > GY - 2 ? GY - 2 : y + 8 + (t - n) / 2)); done; fi
		sty_shot
	done
	[ $jack = 1 ] && SCORE="JACKPOT"
}

# ---------- 6. chat : il guette, bondit sur la pelote, qui roule et ecrit ton temps en laine ----------
sub_cat() {
	mat() { case $1 in C) RGB="150;150;162";; K) RGB="120;220;120";; P) RGB="240;150;170";; M) RGB="220;70;180";; F) RGB="120;80;50";; esac; }
	TITLE="CHAT"; DELAY=0.1
	local SIT=("o.......o.o." "Co......oCCo" "Co.....oCKCo" ".Co..ooCCCPc" "..oCCCCCCo.." "..oCCcCCCo.." "..oCcCCcCo.." "..ooo..ooo..")
	local SIT2=("........o.o." "o.......oCCo" "Co.....oCKCo" ".Co..ooCCCPc" "..oCCCCCCo.." "..oCCcCCCo.." "..oCcCCcCo.." "..ooo..ooo..")
	local CRO=("............" "........o.o." ".o......oCCo" "Co..oooCCKCo" ".CoCCCCCCCPc" "..oCCcCCcCo." "..oCcCCcCCo." "..ooo..ooo..")
	local JMP=(".........o.o" "o.......oCCo" ".CCCCCCCCKCo" "..CCCcCCCCPo" ".o.o....o.o.")
	sty_def 0 0 "${SIT[@]}"; sty_def 1 0 "${SIT2[@]}"; sty_def 2 0 "${CRO[@]}"; sty_def 3 0 "${JMP[@]}"
	sty_def 4 0 ".MM." "MmMM" "MMmM" ".MM."; sty_def 5 0 ".MM." "MMmM" "mMMM" ".MM."
	sty_bg dehors F
	local cx=1 cy=$((GY - 8)) bx=14 by=$((GY - 4)) t k tx=$((PW - wt)) ty=$((GY - 8)) c
	sty_mat M; local YC=$RGB TC; TC=$YC
	for t in 0 1 2 3; do sty_frame; px_spr $((t % 2)) $cx $cy; px_spr 4 $bx $by; sty_shot; done          # il regarde la pelote
	for t in 0 1 2 3; do sty_frame; px_spr 2 $((cx + t % 2)) $cy; px_spr 4 $bx $by; sty_shot; done        # il se tapit
	for k in 0 1 2 3 4 5; do                                                                                # il bondit
		sty_frame; px_spr 3 $((cx + k)) $((GY - 6 - (k < 3 ? k : 5 - k))); px_spr 4 $bx $by; sty_shot
	done
	cx=5   # il atterrit a cote de ton temps, sans le cacher
	for ((bx = 14, k = 0; bx <= PW + 2; bx += 2, k++)); do                                                   # la pelote roule et ecrit ton temps
		sty_frame
		for ((c = 14; c < bx && c < PW; c++)); do sty_set $c $((GY - 1)) "$YC"; done
		sty_tot $tx $ty "$TC" -99 $((bx - 1)); px_spr 0 $cx $cy; px_spr $((4 + k % 2)) $bx $by; sty_shot
	done
	for t in 0 1 0 1 0 1; do sty_frame; for ((c = 14; c < PW; c++)); do sty_set $c $((GY - 1)) "$YC"; done; sty_tot $tx $ty "$TC"; px_spr $t $cx $cy; sty_shot; done
}

# ---------- 11. pong : echange de 3 a 11 coups, tirs directs ou a rebonds, vitesse au hasard ----------
sub_pong() {
	mat() { case $1 in W) RGB="235;235;235";; C) RGB="70;200;230";; M) RGB="225;80;205";; N) RGB="120;120;130";; esac; }
	TITLE="PONG"; DELAY=0.05; SCORE="0 - 0"
	sty_bg terrain
	sty_mat W; local BW=$RGB; sty_mat C; local PC=$RGB; sty_mat M; local PM=$RGB; sty_mat N; local NT=$RGB
	local x y dx dy=1 V=0 c=0 SPD=1 hits=0 NH=$((3 + RANDOM % 6)) ly ry lt rt k i miss="" win
	local YMAX=$((PH - 3))
	for ((i = 0; i < PW; i++)); do BGP[$i]=$NT; BGP[$(((PH - 1) * PW + i))]=$NT; done   # murs et filet, dans le decor
	for ((i = 1; i < PH - 1; i += 2)); do BGP[$((i * PW + PW / 2))]=$NT; done
	court() {  # raquettes et balle
		local i
		sty_frame
		for ((i = 0; i < 4; i++)); do sty_set 1 $((ly + i)) "$PC"; sty_set $((PW - 2)) $((ry + i)) "$PM"; done
		[ -n "$1" ] && { sty_set $x $y "$BW"; sty_set $((x + 1)) $y "$BW"; sty_set $x $((y + 1)) "$BW"; sty_set $((x + 1)) $((y + 1)) "$BW"; }
	}
	shot() {  # nouveau tir : direct ou 1 a 3 rebonds, vitesse 1 a 3
		local nb=$((RANDOM % 5)); [ $nb -le 1 ] && nb=0 || nb=$((nb - 1))
		V=$((nb * (PH - 4))); c=0; SPD=$((1 + RANDOM % 3))
		[ $((RANDOM % 2)) = 0 ] && dy=1 || dy=-1
	}
	x=$((PW / 2)); y=$((PH / 2 - 1)); ly=$((PH / 2 - 2)); ry=$ly; [ $((RANDOM % 2)) = 0 ] && dx=1 || dx=-1; shot
	while :; do
		# les raquettes suivent la balle (la raquette visee rate le dernier coup)
		lt=$((y - 1)); rt=$((y - 1))
		if [ $hits -ge $NH ]; then [ $dx -lt 0 ] && lt=$((y < PH / 2 ? y + 3 : y - 5)); [ $dx -gt 0 ] && rt=$((y < PH / 2 ? y + 3 : y - 5)); fi
		[ $dx -lt 0 ] && { [ $ly -lt $lt ] && ly=$((ly + 1)); [ $ly -gt $lt ] && ly=$((ly - 1)); }
		[ $dx -gt 0 ] && { [ $ry -lt $rt ] && ry=$((ry + 1)); [ $ry -gt $rt ] && ry=$((ry - 1)); }
		[ $ly -lt 1 ] && ly=1; [ $ly -gt $((PH - 5)) ] && ly=$((PH - 5)); [ $ry -lt 1 ] && ry=1; [ $ry -gt $((PH - 5)) ] && ry=$((PH - 5))
		if [ $((c % 2)) = 0 ]; then   # une image tous les 2 pixels (demarrage rapide)
			court 1; sty_shot; for ((k = 1; k < SPD; k++)); do FR+=("${FR[$((${#FR[@]} - 1))]}"); done
		fi
		if [ $x -le 2 ] && [ $dx -lt 0 ]; then
			[ $hits -ge $NH ] && { win=M; break; }
			hits=$((hits + 1)); dx=1; shot
		elif [ $x -ge $((PW - 4)) ] && [ $dx -gt 0 ]; then
			[ $hits -ge $NH ] && { win=C; break; }
			hits=$((hits + 1)); dx=-1; shot
		fi
		x=$((x + dx)); c=$((c + 1))
		if [ $V -gt 0 ] && [ $((c * V / PW)) -gt $(((c - 1) * V / PW)) ]; then
			y=$((y + dy)); [ $y -ge $YMAX ] && { y=$YMAX; dy=-1; }; [ $y -le 1 ] && { y=1; dy=1; }
		fi
	done
	# le point : la balle sort, eclair, ton temps dans la couleur du gagnant
	for k in 1 2 3; do x=$((x + dx)); court 1; sty_shot; done
	if [ $win = C ]; then SCORE="1 - 0"; else SCORE="0 - 1"; fi
	sty_frame; for ((i = 0; i < PW * PH; i++)); do PB[$i]="255;255;255"; done; sty_shot
	[ $win = C ] && c=$PC || c=$PM
	for ((k = 0; k < 14; k++)); do court; [ $k -ge 1 ] && [ $((k % 5)) != 2 ] && sty_tot $(((PW - wt) / 2)) $(((PH - 6) / 2)) "$c"; sty_shot; done
	DELAY=0.05
	# les images de fin restent plus longtemps : on les double
	local n=${#FR[@]} last=()
	for ((k = n - 15; k < n; k++)); do last+=("${FR[$k]}" "${FR[$k]}" "${FR[$k]}"); done
	FR=("${FR[@]:0:$((n - 15))}" "${last[@]}")
}

# ---------- 12. aquarium : poissons, bulles, algues ; ton temps monte en bulles ----------
sub_aqua() {
	mat() { case $1 in O) RGB="245;140;40";; P) RGB="170;90;220";; Y) RGB="245;215;60";; K) RGB="20;20;20";; G) RGB="60;165;85";;
		S) RGB="215;190;125";; B) RGB="200;235;255";; esac; }
	TITLE="AQUARIUM"; DELAY=0.12
	local F=("o..ooo." "OoOOOKo" "OoOoOOo" "o..ooo.")
	local c
	sty_def 0 0 "${F[@]}"; sty_def 1 1 "${F[@]//O/Y}"; sty_def 2 0 "${F[@]//O/P}"
	sty_bg eau S
	for ((c = 0; c < PW; c++)); do sty_mat S $((c % 2 ? -1 : 0)); BGP[$((GY * PW + c))]=$RGB; done
	sty_mat B; local BU=$RGB; sty_mat G; local SG=$RGB; sty_mat g; local SGD=$RGB
	local t k x1=-7 x2=$PW x3=4 bx=() by=() ty=$(((PH - 6) / 2)) tx=$(((PW - wt) / 2)) sy i
	for i in 0 1 2 3 4; do bx+=($((3 + i * 7))); by+=($((PH - 1 - i * 3 % PH))); done
	life() {  # algues, bulles, poissons
		local i h s
		for s in 3 11 $((PW - 5)); do
			h=$((PH / 2 + s % 3))
			for ((i = 0; i < h; i++)); do
				if [ $((i % 2)) = 0 ]; then sty_set $((s + ((i + $1 / 2) % 4 < 2 ? 0 : 1))) $((GY - 1 - i)) "$SG"
				else sty_set $((s + ((i + $1 / 2) % 4 < 2 ? 0 : 1))) $((GY - 1 - i)) "$SGD"; fi
			done
		done
		for i in 0 1 2 3 4; do
			by[$i]=$((by[$i] - 1)); [ ${by[$i]} -lt 0 ] && by[$i]=$((GY - 1))
			sty_set $((bx[$i] + (by[$i] / 2) % 2)) ${by[$i]} "$BU"
		done
		x1=$((x1 + 1)); [ $x1 -gt $PW ] && x1=-7
		x2=$((x2 - 1)); [ $x2 -lt -7 ] && x2=$PW
		x3=$((x3 + 2)); [ $x3 -gt $PW ] && x3=-7
		px_spr 0 $x1 1; px_spr 1 $x2 $((PH / 2 - 1)); px_spr 2 $x3 $((GY - 5))
	}
	for ((t = 0; t < 24; t++)); do sty_frame; life $t; sty_shot; done
	for ((sy = PH; sy >= ty; sy--)); do sty_frame; sty_tot $tx $sy "$BU"; life $((t++)); sty_shot; done     # ton temps monte en bulles
	for ((k = 0; k < 12; k++)); do sty_frame; sty_tot $tx $ty "$BU"; life $((t++)); sty_shot; done
}

# les 32 animations : a_<sujet>_<style>
for _s in rocket mug snail boat slot cat pong aqua; do
	for _y in g a l r; do eval "a_${_s}_${_y}() { px_run $_y $_s; }"; done
done
unset _s _y
