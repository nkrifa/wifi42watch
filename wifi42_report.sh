#!/bin/bash
# Affiche le temps passe sur le Wi-Fi 42Paris.
# Usage :
#   wifi42_report.sh              tous les jours
#   wifi42_report.sh 7            les 7 derniers jours
#   wifi42_report.sh -m           total par mois
#   wifi42_report.sh -m 3         les 3 derniers mois
DIR="${WIFI42_DIR:-$(cd "$(dirname "$0")" && pwd)}"
LOG="$DIR/wifi42.log"
ADJ="$DIR/wifi42_ajustements.txt"
[ -s "$LOG" ] || { echo "Aucune donnee pour l'instant ($LOG)."; exit 0; }

# Le journal garde le format AAAA-MM-JJ (triable) ; l'affichage est en francais.
COMMON='
function hm(m) { return sprintf("%dh%02d", int(m / 60), m % 60) }
function vlen(s,  t) { t = s; return length(s) - gsub(/\303/, "", t) }
function pad(s, w) { return s sprintf("%*s", (w - vlen(s) > 0) ? w - vlen(s) : 0, "") }
function weekday(iso,  y, m, d) {
	y = substr(iso, 1, 4) + 0; m = substr(iso, 6, 2) + 0; d = substr(iso, 9, 2) + 0
	if (m < 3) y--
	return WD[(y + int(y / 4) - int(y / 100) + int(y / 400) + T[m] + d) % 7]
}
function frday(iso) {
	return weekday(iso) " " substr(iso, 9, 2) "/" substr(iso, 6, 2)
}
function frmonth(ym) { return MO[substr(ym, 6, 2) + 0] " " substr(ym, 1, 4) }
BEGIN {
	split("dimanche lundi mardi mercredi jeudi vendredi samedi", w, " ")
	for (i = 1; i <= 7; i++) WD[i - 1] = w[i]
	split("0 3 2 5 0 3 5 1 4 6 2 4", t, " ")
	for (i = 1; i <= 12; i++) T[i] = t[i]
	split("janvier février mars avril mai juin juillet août septembre octobre novembre décembre", MO, " ")
}
'

if [ "$1" = "-m" ] || [ "$1" = "--mois" ]; then
	# ADJ : ajustements manuels "AAAA-MM minutes commentaire" (lignes # ignorees)
	{ grep -v '^#' "$ADJ" 2>/dev/null | awk 'NF >= 2 { print "ADJ", $1, $2 }'; sort -u "$LOG"; } \
	| sort -k1,1 | LC_ALL=C awk -v n="${2:-0}" "$COMMON"'
	function addmonth(mo) { if (!(mo in seen)) { seen[mo] = 1; list[++nm] = mo } }
	$1 == "ADJ" { adj[$2] += $3; addmonth($2); next }
	{
		mo = substr($1, 1, 7); m[mo]++; addmonth(mo)
		if (!($1 in dseen)) { dseen[$1] = 1; nd[mo]++ }
	}
	END {
		for (i = 1; i <= nm; i++) for (j = i + 1; j <= nm; j++)
			if (list[j] < list[i]) { x = list[i]; list[i] = list[j]; list[j] = x }
		start = (n > 0 && nm > n) ? nm - n + 1 : 1
		printf "%s %8s   %5s   %s\n", pad("mois", 15), "temps", "jours", "moyenne/jour"
		for (i = start; i <= nm; i++) {
			mo = list[i]; tot = m[mo] + adj[mo]; total += tot
			avg = (nd[mo] > 0) ? hm(int(m[mo] / nd[mo])) : "-"
			printf "%s %8s   %5d   %s\n", pad(frmonth(mo), 15), hm(tot), nd[mo], avg
		}
		printf "%s %8s\n", pad("TOTAL", 15), hm(total)
		if (nm > 0) print "(moyenne/jour : temps mesure seulement, sans les ajouts)"
	}'
	exit 0
fi

sort -u "$LOG" | LC_ALL=C awk -v n="${1:-0}" "$COMMON"'
{
	d = $1; m[d]++
	if (!(d in first)) first[d] = $2
	last[d] = $2
	if (!(d in seen)) { seen[d] = 1; days[++nd] = d }
}
END {
	start = (n > 0 && nd > n) ? nd - n + 1 : 1
	printf "%s %8s   %s\n", pad("jour", 14), "temps", "arrivee -> depart"
	for (i = start; i <= nd; i++) {
		d = days[i]; total += m[d]
		printf "%s %8s   %s -> %s\n", pad(frday(d), 14), hm(m[d]), first[d], last[d]
	}
	printf "%s %8s\n", pad("TOTAL", 14), hm(total)
}'
