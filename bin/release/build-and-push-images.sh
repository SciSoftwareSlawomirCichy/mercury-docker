#!/bin/bash
# Budowa obrazów Docker i wysyłka do prywatnego rejestru w Nexusie (procedura wydania 211a).
#
# Rejestr: repozytorium docker-hosted na nexus.scisoftware.local (rejestr Dockera na własnym porcie konektora).
# Adres podaje zmienna REGISTRY albo opcja --registry (host:port bez schematu; domyślnie nexus.scisoftware.local:5000, port docker-hosted). Rejestr w Nexusie działa po HTTP, więc
# demon Dockera na maszynie budującej wymaga wpisu "insecure-registries" w daemon.json (albo HTTPS przed Nexusem).
# Logowanie: zmienne NEXUS_USER i NEXUS_PASSWORD (hasło trafia do `docker login --password-stdin`, nie jest wypisywane).
#
# Domyślnie buduje i wysyła tylko obraz serwera (ibpm/mercury:mercury-hgdb-<wersja>, wersja z Dockerfile).
# Obrazy pomocnicze (mercury-lb, postgres, activemq, ehcache, openldap, poi-server; znacznik mercury-hgdb-3.0) dochodzą
# z opcją --all.
#
# PACKAGES_URL (opcjonalnie): źródło pakietów dla --build-arg (domyślnie ARG PACKAGES_URL z Dockerfile: repozytorium raw w Nexusie).
# Użycie: build-and-push-images.sh [--registry host:port] [--all] [--no-push] [--no-build] [--dry-run]
#   --no-build  tylko oznacz (tag) i wyślij obrazy zbudowane wcześniej
#   --no-push   tylko zbuduj
#   --dry-run   wypisz polecenia i nic nie wykonuj
#   --only a,b  tylko obrazy z podanych katalogów (np. mercury-3.0,activemq; razem z --all dla pomocniczych)
#   --bases-from host:port   obrazy bazowe pobierz przez proxy Dockera w Nexusie (BASES_FROM), np. nexus.scisoftware.local:5001

set -u
here=$(cd "$(dirname "$0")" && pwd)
root="$here/../.."
registry="${REGISTRY:-nexus.scisoftware.local:5000}"
bases_from="${BASES_FROM:-}"
only=""
all=0; build=1; push=1; dry=0
while [ $# -gt 0 ]; do
	case "$1" in
	--registry) registry="$2"; shift 2 ;;
	--only) only="$2"; shift 2 ;;
	--all) all=1; shift ;;
	--no-push) push=0; shift ;;
	--no-build) build=0; shift ;;
	--dry-run) dry=1; shift ;;
	--bases-from) bases_from="$2"; shift 2 ;;
	-h | --help) sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
	*) echo "Nieznana opcja: $1"; exit 2 ;;
	esac
done
if [ "$push" -eq 1 ] && [ -z "$registry" ]; then
	echo "Brak adresu rejestru: ustaw REGISTRY (np. REGISTRY=nexus.scisoftware.local:5000) albo --registry. Bez wysyłki: --no-push."
	exit 2
fi

run() {
	echo "+ $*"
	[ "$dry" -eq 1 ] || "$@"
}

full=$(sed -n 's/^ENV HGDB_VERSION \([^ \r]*\).*/\1/p' "$root/mercury-3.0/Dockerfile")
server_version=${full%%.[A-Z]*}
[ -n "$server_version" ] || { echo "BŁĄD: nie znalazłem HGDB_VERSION w mercury-3.0/Dockerfile"; exit 1; }

# katalog | obraz | znacznik
images=("mercury-3.0|ibpm/mercury|mercury-hgdb-$server_version")
if [ "$all" -eq 1 ]; then
	images+=("mercury-lb|ibpm/mercury-lb|mercury-hgdb-3.0" "postgresql|ibpm/postgres|mercury-hgdb-3.0"
		"activemq|ibpm/activemq|mercury-hgdb-3.0-5.19.12" "ehcache|ibpm/ehcache|mercury-hgdb-3.0-3.10.8"
		"poi-server|ibpm/poi-server|mercury-hgdb-3.0")
fi


# obrazy zewnętrzne (utrzymywane w innych repozytoriach, tu tylko pobierane i kopiowane do rejestru wewnętrznego):
# OpenLDAP z repozytorium docker-openldap (Ubuntu). Dołączane z --all (z --only: gdy lista zawiera "external").
external=()
if [ "$all" -eq 1 ]; then
	case ",$only," in ",,"|*",external,"*) external+=("scisoftware/openldap:ubuntu-24.04") ;; esac
fi

# --only katalog1,katalog2: tylko wskazane obrazy (nazwy katalogów, np. mercury-3.0,activemq); wymaga też --all dla obrazów pomocniczych
if [ -n "$only" ]; then
	filtered=()
	for entry in "${images[@]}"; do
		IFS='|' read -r dir _ _ <<< "$entry"
		case ",$only," in *",$dir,"*) filtered+=("$entry") ;; esac
	done
	images=("${filtered[@]+"${filtered[@]}"}")
fi

if [ "$push" -eq 1 ] && [ "$dry" -eq 0 ]; then
	if [ -z "${NEXUS_USER:-}" ] || [ -z "${NEXUS_PASSWORD:-}" ]; then
		echo "Brak NEXUS_USER lub NEXUS_PASSWORD (logowanie do $registry)."
		exit 2
	fi
	echo "$NEXUS_PASSWORD" | docker login "$registry" --username "$NEXUS_USER" --password-stdin || exit 1
fi

# obrazy bazowe przez proxy Dockera w Nexusie (np. nexus.scisoftware.local:5001): pobierz i otaguj pod nazwami z Dockerfile (bez --pull Docker użyje lokalnych)
if [ -n "$bases_from" ]; then
	for entry in "${images[@]}"; do
		IFS='|' read -r dir _ _ <<< "$entry"
		base=$(sed -n 's/^ARG BASE_IMAGE=\(.*\)$/\1/p' "$root/$dir/Dockerfile" | tr -d '\r')
		[ -n "$base" ] || base=$(sed -n 's/^FROM \([^ ]*\).*$/\1/p' "$root/$dir/Dockerfile" | head -1 | tr -d '\r')
		case "$base" in */*) src="$base" ;; *) src="library/$base" ;; esac
		# pierwsze pobranie obrazu przez proxy Nexusa bywa wolne (Nexus pobiera z Docker Hub), więc ponawiam
		ok=0
		for attempt in 1 2 3; do
			if run docker pull "$bases_from/$src"; then ok=1; break; fi
			echo "Pobranie $src nie powiodło się (próba $attempt z 3)"
		done
		[ "$ok" -eq 1 ] && run docker tag "$bases_from/$src" "$base" || exit 1
	done
	for ext in "${external[@]+"${external[@]}"}"; do
		ok=0
		for attempt in 1 2 3; do
			if run docker pull "$bases_from/$ext"; then ok=1; break; fi
			echo "Pobranie $ext nie powiodło się (próba $attempt z 3)"
		done
		[ "$ok" -eq 1 ] && run docker tag "$bases_from/$ext" "$ext" || exit 1
	done
fi

build_args=()
# źródło pakietów (Tomcat, JDK, pakiet instalacyjny itd.): domyślnie repozytorium raw w Nexusie (ARG w Dockerfile); PACKAGES_URL zmienia
[ -n "${PACKAGES_URL:-}" ] && build_args+=(--build-arg "PACKAGES_URL=$PACKAGES_URL")

failed=0
for entry in "${images[@]}"; do
	IFS='|' read -r dir name tag <<< "$entry"
	echo "== $name:$tag (katalog $dir)"
	if [ "$build" -eq 1 ]; then
		(cd "$root/$dir" && run docker build -f Dockerfile --no-cache "${build_args[@]+${build_args[@]}}" -t "$name:$tag" .) || { failed=1; continue; }
	fi
	if [ "$push" -eq 1 ]; then
		run docker tag "$name:$tag" "$registry/$name:$tag" || { failed=1; continue; }
		run docker push "$registry/$name:$tag" || failed=1
	fi
done
if [ "$push" -eq 1 ]; then
	for ext in "${external[@]+"${external[@]}"}"; do
		echo "== $ext (obraz zewnętrzny)"
		run docker tag "$ext" "$registry/$ext" && run docker push "$registry/$ext" || failed=1
	done
fi
exit $failed
