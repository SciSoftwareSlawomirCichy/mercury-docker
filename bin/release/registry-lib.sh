#!/bin/bash
# Wspólne funkcje skryptów wydania: odczyt pliku z danymi rejestrów (registry_credentials.txt).
#
# Plik ma wiersze KLUCZ=WARTOŚĆ (wzór: registry_credentials_example.txt; prawdziwy plik jest w .gitignore), osobno dla
# środowiska DEV (rejestr wewnętrzny w Nexusie) i PRD (publiczny: Docker Hub i repozytorium pakietów):
#   HGDB_REGISTRY_<ENV>_NAMESPACE          przestrzeń nazw obrazów (<namespace>/mercury), np. scisoftware
#   HGDB_REGISTRY_<ENV>_DOCKER             rejestr obrazów: host[:port][/]; pusty albo Docker Hub (docker.io, hub.docker.com)
#                                          oznacza Docker Hub (obrazy bez prefiksu hosta)
#   HGDB_REGISTRY_<ENV>_DOCKER_USER / _DOCKER_PASSWORD      logowanie (docker login)
#   HGDB_REGISTRY_<ENV>_PACKAGES           adres repozytorium raw z pakietami (źródło PACKAGES_URL w Dockerfile'ach)
#   HGDB_REGISTRY_<ENV>_PACKAGES_USER / _PACKAGES_PASSWORD  logowanie do wysyłki pakietów (curl)
# Zmienna środowiskowa o tej samej nazwie ma pierwszeństwo przed plikiem. Plik jest czytany wiersz po wierszu (nie przez
# `source`), więc znaki specjalne w hasłach nie są interpretowane przez powłokę. Hasła nie są wypisywane.
#
# Użycie: . registry-lib.sh; load_registry_env dev|prd [plik]
# Ustawia: REG_NAMESPACE, REG_DOCKER_HOST (pusty = Docker Hub), REG_IMAGE_PREFIX (host/ albo pusty), REG_DOCKER_USER,
# REG_DOCKER_PASSWORD, REG_PACKAGES_URL, REG_PACKAGES_USER, REG_PACKAGES_PASSWORD.

# Ścieżka zrozumiała dla natywnych programów Windows (curl.exe, docker.exe) uruchamianych z powłoki Cygwin/Git Bash: ścieżka
# /cygdrive/d/... albo /tmp/... nie jest dla nich widoczna, więc zamieniam ją na bezwzględną postać D:/... (cygpath -m -a).
# Bez cygpath (Linux, macOS) ścieżka zostaje bez zmian. Użycie: curl -T "$(native_path "$plik")" ...
native_path() {
	if command -v cygpath > /dev/null 2>&1; then cygpath -m -a -- "$1"; else printf '%s' "$1"; fi
}

load_registry_env() {
	local env_name file here key value upper
	env_name=$(printf '%s' "$1" | tr 'a-z' 'A-Z')
	here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
	file="${2:-$here/../../registry_credentials.txt}"
	case "$env_name" in DEV | PRD) ;; *) echo "BŁĄD: środowisko musi być dev albo prd (podano: $1)" >&2; return 2 ;; esac
	if [ ! -f "$file" ]; then
		echo "BŁĄD: brak pliku z danymi rejestrów: $file (wzór: registry_credentials_example.txt)" >&2
		return 2
	fi
	local -A cfg=()
	while IFS= read -r line || [ -n "$line" ]; do
		line=${line%$'\r'}
		case "$line" in '' | '#'*) continue ;; esac
		key=${line%%=*}; value=${line#*=}
		cfg["$key"]="$value"
	done < "$file"
	get() { # nazwa bez prefiksu; zmienna środowiskowa ma pierwszeństwo
		local full="HGDB_REGISTRY_${env_name}_$1"
		if [ -n "${!full:-}" ]; then printf '%s' "${!full}"; else printf '%s' "${cfg[$full]:-}"; fi
	}
	REG_NAMESPACE=$(get NAMESPACE)
	local docker; docker=$(get DOCKER)
	docker=${docker#http://}; docker=${docker#https://}; docker=${docker%%/*}
	case "$docker" in hub.docker.com | docker.io | registry-1.docker.io | index.docker.io) docker="" ;; esac
	REG_DOCKER_HOST="$docker"
	REG_IMAGE_PREFIX=""; [ -n "$docker" ] && REG_IMAGE_PREFIX="$docker/"
	REG_DOCKER_USER=$(get DOCKER_USER); REG_DOCKER_PASSWORD=$(get DOCKER_PASSWORD)
	local packages; packages=$(get PACKAGES); REG_PACKAGES_URL=${packages%/}
	REG_PACKAGES_USER=$(get PACKAGES_USER); REG_PACKAGES_PASSWORD=$(get PACKAGES_PASSWORD)
	unset -f get
	if [ -z "$REG_NAMESPACE" ]; then
		echo "BŁĄD: brak HGDB_REGISTRY_${env_name}_NAMESPACE w $file" >&2
		return 2
	fi
}
