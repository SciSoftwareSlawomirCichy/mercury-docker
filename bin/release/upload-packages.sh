#!/bin/bash
# Wysyłka pakietów potrzebnych do budowy obrazów do repozytorium raw w Nexusie (procedura wydania 211a).
#
# Repozytorium: mercury-docker-packages (raw, hosted) na nexus.scisoftware.local. Dockerfile'e pobierają z niego
# (zmienna PACKAGES_URL) pakiet instalacyjny serwera, Tomcata, JDK, serwer Terracotta i poi-toolkit.
#
# Domyślnie wysyła pliki, które leżą lokalnie:
#   - pakiet instalacyjny o wersji z mercury-3.0/Dockerfile (z ../mercury-cmd/mercury-install-package/releases),
#   - mercury-3.0/install: apache-tomcat-<TOMCAT_VERSION>.tar.gz i JDK (JAVA_PACKAGE z Dockerfile, Java 17),
#   - ehcache/install: ehcache-clustered-<EHCACHE_VERSION>-kit.zip,
#   - poi-server/install: poi-toolkit-<POI_SERVER_VERSION>.zip.
# Plik, który już jest w repozytorium (ten sam rozmiar), jest pomijany, chyba że podano --force.
#
# Użycie: NEXUS_USER=... NEXUS_PASSWORD=... upload-packages.sh [--url URL] [--force] [--dry-run] [plik...]
#   plik...   zamiast domyślnej listy: konkretne pliki (wysyłane pod swoją nazwą)
# Hasło trafia tylko do curl (-u), nie jest wypisywane.

set -u
here=$(cd "$(dirname "$0")" && pwd)
root="$here/../.."
url="${PACKAGES_URL:-http://nexus.scisoftware.local:8081/repository/mercury-docker-packages}"
force=0; dry=0; files=()
while [ $# -gt 0 ]; do
	case "$1" in
	--url) url="$2"; shift 2 ;;
	--force) force=1; shift ;;
	--dry-run) dry=1; shift ;;
	-h | --help) sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
	*) files+=("$1"); shift ;;
	esac
done
url=${url%/}

if [ ${#files[@]} -eq 0 ]; then
	full=$(sed -n 's/^ENV HGDB_VERSION \([^ \r]*\).*/\1/p' "$root/mercury-3.0/Dockerfile")
	tomcat=$(sed -n 's/^ENV TOMCAT_VERSION \([^ \r]*\).*/\1/p' "$root/mercury-3.0/Dockerfile")
	jdk=$(sed -n 's/^ENV JAVA_PACKAGE \([^ \r]*\).*/\1/p' "$root/mercury-3.0/Dockerfile")
	ehcache=$(sed -n 's/^ENV EHCACHE_VERSION \([^ \r#]*\).*/\1/p' "$root/ehcache/Dockerfile" | head -1)
	poi=$(sed -n 's/^ENV POI_SERVER_VERSION \([^ \r]*\).*/\1/p' "$root/poi-server/Dockerfile")
	files=("$root/../mercury-cmd/mercury-install-package/releases/mercury-install-package-$full.zip"
		"$root/mercury-3.0/install/apache-tomcat-$tomcat.tar.gz" "$root/mercury-3.0/install/$jdk"
		"$root/ehcache/install/ehcache-clustered-$ehcache-kit.zip" "$root/poi-server/install/poi-toolkit-$poi.zip")
fi

if [ "$dry" -eq 0 ] && { [ -z "${NEXUS_USER:-}" ] || [ -z "${NEXUS_PASSWORD:-}" ]; }; then
	echo "Brak NEXUS_USER lub NEXUS_PASSWORD."
	exit 2
fi

failed=0
for f in "${files[@]}"; do
	name=$(basename "$f")
	if [ ! -f "$f" ]; then
		echo "BŁĄD: brak pliku $f"
		failed=1
		continue
	fi
	size=$(wc -c < "$f" | tr -d ' ')
	remote=$(curl -s -m 30 -I -u "${NEXUS_USER:-x}:${NEXUS_PASSWORD:-x}" "$url/$name" | tr -d '\r' | awk 'tolower($1) == "content-length:" { print $2 }')
	if [ "$force" -eq 0 ] && [ "$remote" = "$size" ]; then
		echo "POMINIĘTO (już jest, $size B): $name"
		continue
	fi
	echo "WYSYŁAM $name ($((size / 1048576)) MB) -> $url/"
	[ "$dry" -eq 1 ] && continue
	if ! curl --fail -sS -u "$NEXUS_USER:$NEXUS_PASSWORD" -T "$f" "$url/$name"; then
		echo "BŁĄD: wysyłka $name nie powiodła się"
		failed=1
		continue
	fi
	remote=$(curl -s -m 30 -I -u "$NEXUS_USER:$NEXUS_PASSWORD" "$url/$name" | tr -d '\r' | awk 'tolower($1) == "content-length:" { print $2 }')
	if [ "$remote" = "$size" ]; then echo "OK: $name ($remote B)"; else echo "BŁĄD: rozmiar w Nexusie $remote, lokalnie $size ($name)"; failed=1; fi
done
exit $failed
