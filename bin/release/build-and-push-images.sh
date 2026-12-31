#!/bin/bash
# Budowa obrazów Docker i wysyłka do rejestru (procedura wydania 211a/279).
#
# Dane rejestrów (przestrzeń nazw, adres, logowanie, repozytorium pakietów) są w pliku registry_credentials.txt
# (wzór: registry_credentials_example.txt; opis kluczy w registry-lib.sh), osobno dla środowisk:
#   dev  rejestr wewnętrzny w Nexusie (nexus.scisoftware.local:5000, HTTP: demon Dockera budującego wymaga wpisu
#        "insecure-registries" w daemon.json albo HTTPS przed Nexusem),
#   prd  rejestr publiczny (Docker Hub). Wysyłkę prd uruchamia autor.
# Obraz jest budowany raz (źródło pakietów: --build-from, domyślnie dev), a wysyłany do rejestru wybranego opcją --env.
# Wysyłka do prd po budowie dla dev: --env prd --no-build (obrazy lokalne zostają tylko otagowane i wysłane).
#
# Nazwa obrazu: [<host>/]<namespace>/<obraz>:<znacznik>. Znaczniki:
#   serwer          mercury-hgdb-<wersja serwera z Dockerfile>
#   obrazy pomocnicze (opcja --all)  mercury-hgdb-3.0-<wersja produktu z ich Dockerfile>: postgres 17 (wersja główna),
#                   activemq, ehcache i poi-server pełna wersja; mercury-lb bez wersji produktu: mercury-hgdb-3.0
#
# Użycie: build-and-push-images.sh [--env dev|prd] [--build-from dev|prd] [--credentials plik] [--all] [--no-push]
#                                  [--no-build] [--dry-run] [--only a,b] [--bases-from host:port]
#   --env              rejestr docelowy wysyłki (domyślnie dev)
#   --build-from       środowisko, z którego pochodzą pakiety przy budowie (PACKAGES_URL; domyślnie dev)
#   --credentials      plik z danymi rejestrów (domyślnie registry_credentials.txt w katalogu głównym repozytorium)
#   --no-build  tylko oznacz (tag) i wyślij obrazy zbudowane wcześniej
#   --no-push   tylko zbuduj
#   --dry-run   wypisz polecenia i nic nie wykonuj
#   --only a,b  tylko obrazy z podanych katalogów (np. mercury-3.0,activemq; razem z --all dla pomocniczych; "openldap" = obraz
#               z docker-openldap, katalog OPENLDAP_DIR)
#   --bases-from host:port   obrazy bazowe pobierz przez proxy Dockera w Nexusie (BASES_FROM), np. nexus.scisoftware.local:5001

set -u
here=$(cd "$(dirname "$0")" && pwd)
root="$here/../.."
. "$here/registry-lib.sh"
env_push="dev"; env_build="dev"; credentials=""
bases_from="${BASES_FROM:-}"
only=""
all=0; build=1; push=1; dry=0
while [ $# -gt 0 ]; do
	case "$1" in
	--env) env_push="$2"; shift 2 ;;
	--build-from) env_build="$2"; shift 2 ;;
	--credentials) credentials="$2"; shift 2 ;;
	--only) only="$2"; shift 2 ;;
	--all) all=1; shift ;;
	--no-push) push=0; shift ;;
	--no-build) build=0; shift ;;
	--dry-run) dry=1; shift ;;
	--bases-from) bases_from="$2"; shift 2 ;;
	-h | --help) sed -n '2,29p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
	*) echo "Nieznana opcja: $1"; exit 2 ;;
	esac
done

# źródło pakietów przy budowie
load_registry_env "$env_build" ${credentials:+"$credentials"} || exit 2
packages_url="$REG_PACKAGES_URL"
# logowanie do repozytorium pakietów (ARG NEXUS_USER i NEXUS_PASS w Dockerfile); wartości trafiają do budowy ze zmiennych środowiska,
# więc nie są wypisywane w poleceniu
export NEXUS_USER="$REG_PACKAGES_USER" NEXUS_PASS="$REG_PACKAGES_PASSWORD"
# rejestr docelowy
load_registry_env "$env_push" ${credentials:+"$credentials"} || exit 2
namespace="$REG_NAMESPACE"
registry="$REG_DOCKER_HOST"
prefix="$REG_IMAGE_PREFIX"
target="${registry:-Docker Hub}"

run() {
	echo "+ $*"
	[ "$dry" -eq 1 ] || "$@"
}

full=$(sed -n 's/^ENV HGDB_VERSION[ =]\([^ \r]*\).*/\1/p' "$root/mercury-3.0/Dockerfile")
server_version=${full%%.[A-Z]*}
[ -n "$server_version" ] || { echo "BŁĄD: nie znalazłem HGDB_VERSION w mercury-3.0/Dockerfile"; exit 1; }

# wersja produktu z Dockerfile obrazu pomocniczego: ENV <nazwa>=<wersja> (lub starsze ENV <nazwa> <wersja>) albo ARG <nazwa>=<wersja>
dockerfile_value() {
	sed -n -e "s/^ENV $2[ =]\([^ \r#]*\).*/\1/p" -e "s/^ARG $2=\([^ \r#]*\).*/\1/p" "$root/$1/Dockerfile" | head -1
}
pg_version=$(dockerfile_value postgresql POSTGRES_VERSION)
activemq_version=$(dockerfile_value activemq ACTIVEMQ_VERSION)
ehcache_version=$(dockerfile_value ehcache EHCACHE_VERSION)
poi_version=$(dockerfile_value poi-server POI_SERVER_VERSION)
for v in "$pg_version" "$activemq_version" "$ehcache_version" "$poi_version"; do
	[ -n "$v" ] || { echo "BŁĄD: nie znalazłem wersji produktu w Dockerfile obrazu pomocniczego"; exit 1; }
done

# katalog | obraz | znacznik
images=("mercury-3.0|$namespace/mercury|mercury-hgdb-$server_version")
if [ "$all" -eq 1 ]; then
	images+=("mercury-lb|$namespace/mercury-lb|mercury-hgdb-3.0" "postgresql|$namespace/postgres|mercury-hgdb-3.0-${pg_version%%.*}"
		"activemq|$namespace/activemq|mercury-hgdb-3.0-$activemq_version" "ehcache|$namespace/ehcache|mercury-hgdb-3.0-$ehcache_version"
		"poi-server|$namespace/poi-server|mercury-hgdb-3.0-$poi_version")
fi

# OpenLDAP: obraz z osobnego repozytorium docker-openldap (katalog: OPENLDAP_DIR, domyślnie ../docker-openldap obok tego repozytorium).
# Znacznik <wersja slapd>-ubuntu-<wersja systemu> wynika z zawartości obrazu (odczytywany po budowie), np. 2.6.13-ubuntu-26.04.
# Dołączany z --all (z --only: gdy lista zawiera "openldap").
openldap_dir="${OPENLDAP_DIR:-$root/../docker-openldap}"
openldap=0
if [ "$all" -eq 1 ]; then
	case ",$only," in ",,"|*",openldap,"*) openldap=1 ;; esac
fi
openldap_local="$namespace/openldap:build"
openldap_tag() { # znacznik z zawartości obrazu lokalnego
	local v os
	v=$(docker run --rm --entrypoint slapd "$openldap_local" -VV 2>&1 | sed -n 's/.*slapd \([0-9.]*\).*/\1/p')
	os=$(docker run --rm --entrypoint sh "$openldap_local" -c '. /etc/os-release; echo $VERSION_ID')
	[ -n "$v" ] && [ -n "$os" ] && echo "$v-ubuntu-$os"
}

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
	if [ -z "$REG_DOCKER_USER" ] || [ -z "$REG_DOCKER_PASSWORD" ]; then
		echo "Brak użytkownika lub hasła rejestru (HGDB_REGISTRY_${env_push^^}_DOCKER_USER i _DOCKER_PASSWORD)."
		exit 2
	fi
	echo "$REG_DOCKER_PASSWORD" | docker login ${registry:+"$registry"} --username "$REG_DOCKER_USER" --password-stdin || exit 1
fi
echo "Rejestr docelowy: $target, przestrzeń nazw: $namespace (środowisko $env_push); pakiety do budowy: ${packages_url:-domyślne z Dockerfile}"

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
	if [ "$openldap" -eq 1 ] && [ "$build" -eq 1 ]; then
		ubuntu_v=$(sed -n 's/^ARG UBUNTU_VERSION=\(.*\)$/\1/p' "$openldap_dir/Dockerfile" | tr -d '\r')
		[ -n "$ubuntu_v" ] || { echo "BŁĄD: brak ARG UBUNTU_VERSION w $openldap_dir/Dockerfile"; exit 1; }
		ok=0
		for attempt in 1 2 3; do
			if run docker pull "$bases_from/library/ubuntu:$ubuntu_v"; then ok=1; break; fi
			echo "Pobranie ubuntu:$ubuntu_v nie powiodło się (próba $attempt z 3)"
		done
		[ "$ok" -eq 1 ] && run docker tag "$bases_from/library/ubuntu:$ubuntu_v" "ubuntu:$ubuntu_v" || exit 1
	fi
fi

build_args=()
# źródło pakietów (Tomcat, JDK, pakiet instalacyjny itd.): repozytorium raw środowiska --build-from; bez wartości obowiązuje ARG z Dockerfile
[ -n "$packages_url" ] && build_args+=(--build-arg "PACKAGES_URL=$packages_url")
[ -n "${NEXUS_USER:-}" ] && build_args+=(--build-arg NEXUS_USER --build-arg NEXUS_PASS)

failed=0
for entry in "${images[@]}"; do
	IFS='|' read -r dir name tag <<< "$entry"
	echo "== $name:$tag (katalog $dir)"
	if [ "$build" -eq 1 ]; then
		(cd "$root/$dir" && run docker build -f Dockerfile --no-cache "${build_args[@]+${build_args[@]}}" -t "$name:$tag" .) || { failed=1; continue; }
	fi
	if [ "$push" -eq 1 ]; then
		if [ -n "$prefix" ]; then
			run docker tag "$name:$tag" "$prefix$name:$tag" || { failed=1; continue; }
		fi
		run docker push "$prefix$name:$tag" || failed=1
	fi
done
if [ "$openldap" -eq 1 ]; then
	echo "== $namespace/openldap (katalog $openldap_dir)"
	if [ "$build" -eq 1 ]; then
		if [ -f "$openldap_dir/Dockerfile" ]; then
			(cd "$openldap_dir" && run docker build -f Dockerfile --no-cache -t "$openldap_local" .) || failed=1
		else
			echo "BŁĄD: brak $openldap_dir/Dockerfile (OPENLDAP_DIR)"; failed=1
		fi
	fi
	if [ "$failed" -eq 0 ]; then
		if [ "$dry" -eq 1 ]; then
			ldap_tag="<wersja slapd>-ubuntu-<wersja systemu>"
		else
			ldap_tag=$(openldap_tag) || ldap_tag=""
		fi
		if [ -z "$ldap_tag" ]; then
			echo "BŁĄD: nie udało się ustalić znacznika obrazu $openldap_local (czy obraz został zbudowany?)"; failed=1
		else
			echo "   znacznik: $ldap_tag"
			run docker tag "$openldap_local" "$namespace/openldap:$ldap_tag" || failed=1
			if [ "$push" -eq 1 ]; then
				if [ -n "$prefix" ]; then run docker tag "$openldap_local" "$prefix$namespace/openldap:$ldap_tag" || failed=1; fi
				run docker push "$prefix$namespace/openldap:$ldap_tag" || failed=1
			fi
		fi
	fi
fi
exit $failed
