#!/bin/bash
# Kontrola konfiguracji pamięci klastrowych Ehcache przed wydaniem (zadanie 118, procedura wydania 211a).
#
# Sprawdza w podanych plikach ehcache*.xml i konfiguracjach serwera Terracotta (tc-config.xml, node*-config.xml):
#   1. wymagane regiony klastrowe (zadanie 118) mają zasób <terracotta:clustered-dedicated>; bez niego sam
#      <terracotta:clustered-store> nie współdzieli pamięci w klastrze (obserwacja 144). Pamięci lokalne z
#      clustered-store bez zasobu są dopuszczalne (tylko informacja),
#   2. ten sam alias ma identyczny rozmiar clustered-dedicated we wszystkich plikach (inaczej start kończy się
#      InvalidServerStoreConfigurationException),
#   3. suma rozmiarów klastrowych w pliku mieści się w primary-server-resource serwera Terracotta (ostrzeżenie, gdy
#      zajęte jest więcej niż 70%).
#
# Użycie: verify-cache-config.sh plik...   (pliki ehcache*.xml oraz pliki konfiguracji serwera Terracotta)
# Kod wyjścia: 0 = bez błędów (ostrzeżenia dopuszczalne), 1 = błąd, 2 = zły sposób użycia.

set -u
if [ $# -eq 0 ] || [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
	sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'
	exit 2
fi

errors=0
warnings=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Wypisuje "alias<TAB>MB" dla pamięci z zasobem klastrowym oraz "!alias" dla pamięci ze spójnością klastrową bez zasobu.
parse_ehcache() {
	awk '
		function mb(v, u) { return (u == "GB") ? v * 1024 : (u == "KB" ? v / 1024 : v) }
		/<eh:cache[ \t]+alias=/ {
			match($0, /alias="[^"]*"/); alias = substr($0, RSTART + 7, RLENGTH - 8); size = ""; store = 0
		}
		/<terracotta:clustered-dedicated/ {
			u = "MB"; if (match($0, /unit="[A-Za-z]*"/)) { u = substr($0, RSTART + 6, RLENGTH - 7) }
			v = $0; sub(/^[^>]*>/, "", v); sub(/<.*$/, "", v); size = mb(v + 0, u)
		}
		/<terracotta:clustered-store/ { store = 1 }
		/<\/eh:cache>/ {
			if (alias != "") {
				if (size != "") { printf "%s\t%s\n", alias, size }
				else if (store) { printf "!%s\t0\n", alias }
			}
			alias = ""
		}
	' "$1"
}

# Wypisuje rozmiar primary-server-resource w MB (pusty, gdy plik nie jest konfiguracją serwera Terracotta).
parse_resource() {
	awk '
		/name="primary-server-resource"/ {
			u = "MB"; if (match($0, /unit="[A-Za-z]*"/)) { u = substr($0, RSTART + 6, RLENGTH - 7) }
			v = $0; sub(/^[^>]*>/, "", v); sub(/<.*$/, "", v); v = v + 0
			if (u == "GB") { v = v * 1024 }
			print v; exit
		}
	' "$1"
}

ehcache_files=()
resources=()
for f in "$@"; do
	if [ ! -f "$f" ]; then
		echo "BŁĄD: brak pliku $f"
		errors=$((errors + 1))
		continue
	fi
	res=$(parse_resource "$f")
	if [ -n "$res" ]; then
		resources+=("$f=$res")
	else
		ehcache_files+=("$f")
	fi
done

# 1 i 2: aliasy
: > "$tmp/all.tsv"
for f in "${ehcache_files[@]+"${ehcache_files[@]}"}"; do
	parse_ehcache "$f" > "$tmp/one.tsv"
	while IFS=$'\t' read -r alias size; do
		case "$alias" in
		!*)
			printf '%s
' "${alias#!}" >> "$tmp/local_$(echo "$f" | cksum | cut -d' ' -f1)"
			;;
		*)
			printf '%s\t%s\t%s\n' "$alias" "$size" "$f" >> "$tmp/all.tsv"
			;;
		esac
	done < "$tmp/one.tsv"
done
cut -f1 "$tmp/all.tsv" | sort -u | while read -r alias; do
	sizes=$(awk -F'\t' -v a="$alias" '$1 == a { print $2 }' "$tmp/all.tsv" | sort -u)
	if [ "$(echo "$sizes" | wc -l)" -gt 1 ]; then
		echo "BŁĄD: pamięć '$alias' ma różne rozmiary clustered-dedicated (MB): $(echo $sizes | tr ' ' ',')"
		awk -F'\t' -v a="$alias" '$1 == a { printf "         %s MB  %s\n", $2, $3 }' "$tmp/all.tsv"
		echo 1 >> "$tmp/errors"
	fi
done
[ -f "$tmp/errors" ] && errors=$((errors + $(wc -l < "$tmp/errors")))

# wymagane regiony klastrowe, zależnie od nazwy pliku
required_for() {
	case "$(basename "$1")" in
	ehcacheDefault.xml) echo "default-update-timestamps-region CaseGlobalTransactionCache CaseMetadataCache CaseObjectMapCacheShared CaseMapperShared" ;;
	ehcacheCommon.xml) echo "default-update-timestamps-region" ;;
	*) echo "" ;;
	esac
}
for f in "${ehcache_files[@]+"${ehcache_files[@]}"}"; do
	for alias in $(required_for "$f"); do
		if ! awk -F'	' -v a="$alias" -v f="$f" '$1 == a && $3 == f { found = 1 } END { exit found ? 0 : 1 }' "$tmp/all.tsv"; then
			echo "BŁĄD: $f: brak wymaganej pamięci klastrowej '$alias' (clustered-dedicated)"
			errors=$((errors + 1))
		fi
	done
	local_file="$tmp/local_$(echo "$f" | cksum | cut -d' ' -f1)"
	if [ -f "$local_file" ]; then
		echo "INFO: $f: pamięci lokalne z clustered-store bez zasobu klastrowego: $(wc -l < "$local_file")"
	fi
done

# 3: suma w pliku a zasób serwera
for f in "${ehcache_files[@]+"${ehcache_files[@]}"}"; do
	sum=$(awk -F'\t' -v f="$f" '$3 == f { s += $2 } END { print s + 0 }' "$tmp/all.tsv")
	echo "INFO: $f: suma clustered-dedicated = ${sum} MB"
	for r in "${resources[@]+"${resources[@]}"}"; do
		rfile=${r%=*}
		rmb=${r##*=}
		if [ "$(awk -v s="$sum" -v r="$rmb" 'BEGIN { print (s > r) ? 1 : 0 }')" = "1" ]; then
			echo "BŁĄD: $f: suma ${sum} MB przekracza primary-server-resource ${rmb} MB ($rfile)"
			errors=$((errors + 1))
		elif [ "$(awk -v s="$sum" -v r="$rmb" 'BEGIN { print (s > 0.7 * r) ? 1 : 0 }')" = "1" ]; then
			echo "OSTRZEŻENIE: $f: suma ${sum} MB zajmuje ponad 70% primary-server-resource ${rmb} MB ($rfile); rozważ zwiększenie zasobu"
			warnings=$((warnings + 1))
		fi
	done
done

echo "Wynik: błędy=$errors, ostrzeżenia=$warnings"
[ "$errors" -eq 0 ]
