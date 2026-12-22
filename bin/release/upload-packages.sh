#!/bin/bash
# Wysyłka pakietów potrzebnych do budowy obrazów do repozytorium raw w Nexusie (procedura wydania 211a/279).
#
# Repozytorium: mercury-docker-packages (raw, hosted): dev na nexus.scisoftware.local, prd publicznie na
# nexusrepo.scisoftware.pl (adresy i dane logowania: registry_credentials.txt, klucze HGDB_REGISTRY_<ENV>_PACKAGES*;
# opis w registry-lib.sh). Dockerfile'e pobierają z niego (zmienna PACKAGES_URL) pakiet instalacyjny serwera, Tomcata,
# JDK, serwer Terracotta i poi-toolkit. Wysyłkę do prd uruchamia autor.
#
# Domyślnie wysyła pliki, które leżą lokalnie:
#   - pakiet instalacyjny o wersji z mercury-3.0/Dockerfile (z ../mercury-cmd/mercury-install-package/releases),
#     dla PostgreSQL (dokładnie ta nazwa, z datą z Dockerfile) oraz dla pozostałych baz z listy --db / DB_PROVIDERS
#     (domyślnie ORACLE MYSQL MSSQL; najnowszy plik mercury-install-package-<wersja>.<BAZA>.<data>.zip; brak pakietu
#     bazy innej niż PostgreSQL jest tylko zgłaszany, brak pakietu PostgreSQL jest błędem),
#   - mercury-3.0/install: apache-tomcat-<TOMCAT_VERSION>.tar.gz i JDK (JAVA_PACKAGE z Dockerfile, Java 17),
#   - ehcache/install: ehcache-clustered-<EHCACHE_VERSION>-kit.zip,
#   - poi-server/install: poi-toolkit-<POI_SERVER_VERSION>.zip.
# Plik, który już jest w repozytorium (ten sam rozmiar), jest pomijany, chyba że podano --force.
#
# Użycie: upload-packages.sh [--env dev|prd] [--credentials plik] [--url URL] [--db "BAZY"] [--force] [--dry-run] [plik...]
#   --db           bazy pakietów instalacyjnych, np. "ORACLE MSSQL" albo "POSTGRESQL" (domyślnie zmienna DB_PROVIDERS albo
#                  "POSTGRESQL ORACLE MYSQL MSSQL")
#   --env          repozytorium docelowe (domyślnie dev)
#   --credentials  plik z danymi rejestrów (domyślnie registry_credentials.txt w katalogu głównym repozytorium)
#   --url          adres repozytorium zamiast wartości z pliku
#   plik...        zamiast domyślnej listy: konkretne pliki (wysyłane pod swoją nazwą)
# Hasło trafia tylko do curl (-u), nie jest wypisywane.
# Błąd HTTP 429 (ograniczenie tempa żądań w Nexusie) kończy skrypt kodem 3; pauza między żądaniami: PAUSE (s, domyślnie 2).

set -u
here=$(cd "$(dirname "$0")" && pwd)
root="$here/../.."
. "$here/registry-lib.sh"
env_name="dev"; credentials=""; url=""
force=0; dry=0; files=(); dbs="${DB_PROVIDERS:-POSTGRESQL ORACLE MYSQL MSSQL}"
while [ $# -gt 0 ]; do
	case "$1" in
	--env) env_name="$2"; shift 2 ;;
	--credentials) credentials="$2"; shift 2 ;;
	--url) url="$2"; shift 2 ;;
	--db) dbs="$2"; shift 2 ;;
	--force) force=1; shift ;;
	--dry-run) dry=1; shift ;;
	-h | --help) sed -n '2,32p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
	*) files+=("$1"); shift ;;
	esac
done
load_registry_env "$env_name" ${credentials:+"$credentials"} || exit 2
[ -n "$url" ] || url="$REG_PACKAGES_URL"
url=${url%/}
[ -n "$url" ] || { echo "BŁĄD: brak adresu repozytorium pakietów (HGDB_REGISTRY_${env_name^^}_PACKAGES albo --url)"; exit 2; }
NEXUS_USER="$REG_PACKAGES_USER"; NEXUS_PASSWORD="$REG_PACKAGES_PASSWORD"

if [ ${#files[@]} -eq 0 ]; then
	full=$(sed -n 's/^ENV HGDB_VERSION \([^ \r]*\).*/\1/p' "$root/mercury-3.0/Dockerfile")
	tomcat=$(sed -n 's/^ENV TOMCAT_VERSION \([^ \r]*\).*/\1/p' "$root/mercury-3.0/Dockerfile")
	jdk=$(sed -n 's/^ENV JAVA_PACKAGE \([^ \r]*\).*/\1/p' "$root/mercury-3.0/Dockerfile")
	ehcache=$(sed -n 's/^ENV EHCACHE_VERSION \([^ \r#]*\).*/\1/p' "$root/ehcache/Dockerfile" | head -1)
	poi=$(sed -n 's/^ENV POI_SERVER_VERSION \([^ \r]*\).*/\1/p' "$root/poi-server/Dockerfile")
	rel="$root/../mercury-cmd/mercury-install-package/releases"
	ver=${full%%.POSTGRESQL.*}
	for db in ${dbs//,/ }; do
		db=${db^^}
		if [ "$db" = "POSTGRESQL" ]; then
			files+=("$rel/mercury-install-package-$full.zip")
		else
			# najnowszy pakiet bazy (data w nazwie sortuje się leksykalnie)
			pkg=$(ls "$rel"/mercury-install-package-"$ver"."$db".*.zip 2> /dev/null | sort | tail -1)
			if [ -n "$pkg" ]; then files+=("$pkg"); else echo "POMINIĘTO pakiet bazy $db: brak $rel/mercury-install-package-$ver.$db.<data>.zip"; fi
		fi
	done
	files+=("$root/mercury-3.0/install/apache-tomcat-$tomcat.tar.gz" "$root/mercury-3.0/install/$jdk"
		"$root/ehcache/install/ehcache-clustered-$ehcache-kit.zip" "$root/poi-server/install/poi-toolkit-$poi.zip")
fi

if [ "$dry" -eq 0 ] && { [ -z "${NEXUS_USER:-}" ] || [ -z "${NEXUS_PASSWORD:-}" ]; }; then
	echo "Brak użytkownika lub hasła repozytorium pakietów (HGDB_REGISTRY_${env_name^^}_PACKAGES_USER i _PACKAGES_PASSWORD)."
	exit 2
fi

# Nexus (Community) ogranicza tempo żądań z uwierzytelnieniem (błąd HTTP 429, nagłówek Retry-After); kolejne próby w tym czasie
# przedłużają ograniczenie. Dlatego między żądaniami jest pauza (PAUSE sekund, domyślnie 2), a po pierwszym błędzie HTTP 429
# skrypt kończy działanie (kod 3), zamiast ponawiać żądania dla pozostałych plików.
pause="${PAUSE:-2}"
stop_on_429() { # kod HTTP, nagłówki odpowiedzi
	if [ "$1" = "429" ]; then
		retry=$(printf '%s' "$2" | tr -d '\r' | awk 'tolower($1) == "retry-after:" { print $2 }')
		echo "BŁĄD: Nexus ogranicza tempo żądań (błąd HTTP 429, Retry-After: ${retry:-?} s). Przerywam; nie ponawiaj przez kilka minut."
		exit 3
	fi
}
# HEAD: ustawia remote_code i remote_size
remote_head() {
	local headers
	headers=$(curl -s -m 30 -I -u "$NEXUS_USER:$NEXUS_PASSWORD" "$url/$1")
	remote_code=$(printf '%s' "$headers" | tr -d '\r' | awk 'NR == 1 { print $2 }')
	stop_on_429 "$remote_code" "$headers"
	remote_size=$(printf '%s' "$headers" | tr -d '\r' | awk 'tolower($1) == "content-length:" { print $2 }')
	sleep "$pause"
}

failed=0
for f in "${files[@]}"; do
	name=$(basename "$f")
	if [ ! -f "$f" ]; then
		echo "BŁĄD: brak pliku $f"
		failed=1
		continue
	fi
	size=$(wc -c < "$f" | tr -d ' ')
	remote_size=""
	[ "$dry" -eq 1 ] || remote_head "$name"
	if [ "$force" -eq 0 ] && [ "$remote_size" = "$size" ]; then
		echo "POMINIĘTO (już jest, $size B): $name"
		continue
	fi
	echo "WYSYŁAM $name ($((size / 1048576)) MB) -> $url/"
	[ "$dry" -eq 1 ] && continue
	put_headers=$(mktemp)
	code=$(curl -sS -o /dev/null -D "$(native_path "$put_headers")" -w '%{http_code}' -u "$NEXUS_USER:$NEXUS_PASSWORD" -T "$(native_path "$f")" "$url/$name")
	stop_on_429 "$code" "$(cat "$put_headers")"
	rm -f "$put_headers"
	case "$code" in
	2??) ;;
	*) echo "BŁĄD: wysyłka $name nie powiodła się (HTTP $code)"; failed=1; continue ;;
	esac
	sleep "$pause"
	remote_head "$name"
	if [ "$remote_size" = "$size" ]; then echo "OK: $name ($remote_size B)"; else echo "BŁĄD: rozmiar w Nexusie $remote_size, lokalnie $size ($name)"; failed=1; fi
done
exit $failed
