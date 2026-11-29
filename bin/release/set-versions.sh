#!/bin/bash
# Podbicie wersji wydania w mercury-docker i mercury-cmd (procedura wydania 211a).
#
# Zmienia w repozytorium mercury-docker (pliki śledzone przez git, bez .gitignore i plików binarnych) bieżącą wersję
# obrazu (odczytaną z Dockerfile) na nową, a w głównym pom.xml repozytorium mercury-cmd właściwości
# mercury.srv.version, mercury.lib.version i hgdb-client.version. Wersja serwera jest też wersją pakietu
# instalacyjnego i znacznikiem obrazu (ibpm/mercury:mercury-hgdb-<wersja>).
#
# Użycie: set-versions.sh --srv 3.0.4.57 [--lib 3.0.4.57] [--client 3.1.4.19] [--db POSTGRESQL] [--date 20261104]
#                         [--docker-dir ../..] [--cmd-dir ../../../mercury-cmd] [--apply]
# Bez --apply skrypt tylko pokazuje, co zmieni (tryb próbny). Nie wykonuje commitów.

set -u
here=$(cd "$(dirname "$0")" && pwd)
docker_dir="$here/../.."
cmd_dir="$here/../../../mercury-cmd"
srv=""; lib=""; client=""; db="POSTGRESQL"; date_stamp=$(date +%Y%m%d); apply=0

while [ $# -gt 0 ]; do
	case "$1" in
	--srv) srv="$2"; shift 2 ;;
	--lib) lib="$2"; shift 2 ;;
	--client) client="$2"; shift 2 ;;
	--db) db="$2"; shift 2 ;;
	--date) date_stamp="$2"; shift 2 ;;
	--docker-dir) docker_dir="$2"; shift 2 ;;
	--cmd-dir) cmd_dir="$2"; shift 2 ;;
	--apply) apply=1; shift ;;
	-h | --help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
	*) echo "Nieznana opcja: $1"; exit 2 ;;
	esac
done
if [ -z "$srv" ]; then
	echo "Brak wymaganej opcji --srv (wersja serwera, np. 3.0.4.57). Pomoc: --help"
	exit 2
fi
docker_dir=$(cd "$docker_dir" && pwd) || exit 2
cmd_dir=$(cd "$cmd_dir" && pwd) || exit 2

dockerfile="$docker_dir/mercury-3.0/Dockerfile"
current_full=$(sed -n 's/^ENV HGDB_VERSION \([^ \r]*\).*/\1/p' "$dockerfile")
if [ -z "$current_full" ]; then
	echo "BŁĄD: nie znalazłem 'ENV HGDB_VERSION' w $dockerfile"
	exit 1
fi
# bieżąca wersja bazowa = część przed ".<DB>.<data>"
current_base=${current_full%%.[A-Z]*}
new_full="$srv.$db.$date_stamp"
echo "Wersja obrazu:  $current_base  ->  $srv   (HGDB_VERSION: $current_full  ->  $new_full)"
[ -n "$lib" ] && echo "mercury-cmd:    mercury.lib.version -> $lib"
[ -n "$client" ] && echo "mercury-cmd:    hgdb-client.version -> $client"
[ "$apply" -eq 1 ] && echo "Tryb: ZASTOSOWANIE zmian" || echo "Tryb: próbny (dodaj --apply, aby zmienić pliki)"

changed=0
if [ "$current_base" != "$srv" ]; then
	# pliki tekstowe śledzone przez git, zawierające bieżącą wersję bazową (poza .gitignore)
	while IFS= read -r f; do
		case "$f" in */.gitignore | .gitignore) continue ;; esac
		count=$(grep -c -F "$current_base" "$docker_dir/$f")
		echo "  mercury-docker/$f: $count wystąpień"
		if [ "$apply" -eq 1 ]; then
			if [ "$f" = "mercury-3.0/Dockerfile" ]; then
				sed -i "s/^ENV HGDB_VERSION .*/ENV HGDB_VERSION $new_full/" "$docker_dir/$f"
			fi
			sed -i "s/$(printf '%s' "$current_base" | sed 's/\./\\./g')/$srv/g" "$docker_dir/$f"
		fi
		changed=$((changed + 1))
	done < <(git -C "$docker_dir" grep -I -l -F "$current_base" -- . ':!*.gitignore')
else
	echo "  mercury-docker: wersja bazowa bez zmian ($current_base)"
fi

pom="$cmd_dir/pom.xml"
set_prop() {
	local name="$1" value="$2"
	[ -z "$value" ] && return 0
	local old
	old=$(sed -n "s|.*<$name>\([^<]*\)</$name>.*|\1|p" "$pom" | head -1)
	if [ -z "$old" ]; then
		echo "  BŁĄD: brak właściwości $name w $pom"
		return 1
	fi
	echo "  mercury-cmd/pom.xml: $name  $old -> $value"
	if [ "$apply" -eq 1 ]; then
		sed -i "s|<$name>[^<]*</$name>|<$name>$value</$name>|" "$pom"
	fi
	changed=$((changed + 1))
}
set_prop mercury.srv.version "$srv" || exit 1
set_prop mercury.lib.version "$lib" || exit 1
set_prop hgdb-client.version "$client" || exit 1

echo "Pozycji do zmiany: $changed"
if [ "$apply" -eq 1 ]; then
	echo "Sprawdź: git -C $docker_dir diff --stat ; git -C $cmd_dir diff"
fi
