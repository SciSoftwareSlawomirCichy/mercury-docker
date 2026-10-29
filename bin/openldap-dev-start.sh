#!/bin/bash
# Uruchamia przykładowy OpenLDAP (mercury-docker/openldap) do testów deweloperskich.
#
# Użycie:
#   openldap-dev-start.sh            buduje obraz, jeśli go nie ma; tworzy lub uruchamia kontener
#   openldap-dev-start.sh --rebuild  przebudowuje obraz (--no-cache) i tworzy kontener od nowa
#   openldap-dev-start.sh --reset    usuwa kontener i wolumeny (dane LDAP) i tworzy je od nowa
#   openldap-dev-start.sh --stop     zatrzymuje kontener (dane zostają)
#
# Parametry można nadpisać zmiennymi środowiskowymi (wartości domyślne pochodzą z Dockerfile i README):
#   LDAP_ORG_DC, LDAP_OLC_SUFFIX, LDAP_ROOT_CN, LDAP_ROOT_PASSWD, LDAP_TECHNICAL_USER_PASSWD,
#   LDAP_PORT (389), LDAPS_PORT (636), LDAP_CONTAINER (openldap), LDAP_IMAGE (ibpm/openldap:mercury-hgdb-3.0)

set -o pipefail
# Git Bash na Windows nie może zamieniać ścieżek w poleceniach docker exec.
export MSYS_NO_PATHCONV=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LDAP_DIR="$(cd "$SCRIPT_DIR/../openldap" && pwd)"
# Docker jest programem Windows, więc w Cygwin i Git Bash ścieżki muszą mieć postać Windows (D:/...).
if command -v cygpath >/dev/null 2>&1; then
	LDAP_DIR="$(cygpath -m "$LDAP_DIR")"
fi

LDAP_ORG_DC="${LDAP_ORG_DC:-sample}"
LDAP_OLC_SUFFIX="${LDAP_OLC_SUFFIX:-dc=${LDAP_ORG_DC},dc=example,dc=com}"
LDAP_ROOT_CN="${LDAP_ROOT_CN:-Manager}"
LDAP_ROOT_DN="cn=${LDAP_ROOT_CN},${LDAP_OLC_SUFFIX}"
LDAP_ROOT_PASSWD="${LDAP_ROOT_PASSWD:-secret}"
LDAP_TECHNICAL_USER_PASSWD="${LDAP_TECHNICAL_USER_PASSWD:-secret}"
LDAP_PORT="${LDAP_PORT:-389}"
LDAPS_PORT="${LDAPS_PORT:-636}"
CONTAINER="${LDAP_CONTAINER:-openldap}"
IMAGE="${LDAP_IMAGE:-ibpm/openldap:mercury-hgdb-3.0}"
VOLUME_DB="${CONTAINER}_database"
VOLUME_CONFIG="${CONTAINER}_config"

MODE="start"
case "$1" in
	--rebuild) MODE="rebuild" ;;
	--reset) MODE="reset" ;;
	--stop) MODE="stop" ;;
	"") ;;
	*) echo "Nieznany parametr: $1"; sed -n '2,10p' "$0"; exit 1 ;;
esac

if ! docker info >/dev/null 2>&1; then
	echo "BŁĄD: nie można połączyć się z daemonem Dockera. Uruchom Docker Desktop i spróbuj ponownie."
	exit 1
fi

container_exists() { docker ps -a --format '{{.Names}}' | grep -qx "$CONTAINER"; }
container_running() { docker ps --format '{{.Names}}' | grep -qx "$CONTAINER"; }
image_exists() { docker image inspect "$IMAGE" >/dev/null 2>&1; }

remove_container() {
	if container_exists; then
		echo "Usuwanie kontenera $CONTAINER..."
		docker rm -f "$CONTAINER" >/dev/null
	fi
}

if [ "$MODE" = "stop" ]; then
	container_running && docker stop "$CONTAINER" >/dev/null && echo "Zatrzymano $CONTAINER."
	exit 0
fi

if [ "$MODE" = "rebuild" ] || ! image_exists; then
	echo "Budowanie obrazu $IMAGE (kompilacja OpenLDAP, kilka minut)..."
	BUILD_ARGS=""
	[ "$MODE" = "rebuild" ] && BUILD_ARGS="--no-cache"
	if ! docker build $BUILD_ARGS -f "$LDAP_DIR/Dockerfile" -t "$IMAGE" "$LDAP_DIR"; then
		echo "BŁĄD: budowanie obrazu nie powiodło się."
		exit 1
	fi
	remove_container
fi

if [ "$MODE" = "reset" ]; then
	remove_container
	echo "Usuwanie wolumenów $VOLUME_DB i $VOLUME_CONFIG..."
	docker volume rm "$VOLUME_DB" "$VOLUME_CONFIG" >/dev/null 2>&1
fi

if container_running; then
	echo "Kontener $CONTAINER już działa."
elif container_exists; then
	echo "Uruchamianie istniejącego kontenera $CONTAINER..."
	docker start "$CONTAINER" >/dev/null || exit 1
else
	echo "Tworzenie kontenera $CONTAINER..."
	docker run --name "$CONTAINER" -p "$LDAP_PORT:389" -p "$LDAPS_PORT:636" \
		--env LDAP_ORG_DC="$LDAP_ORG_DC" \
		--env LDAP_OLC_SUFFIX="$LDAP_OLC_SUFFIX" \
		--env LDAP_ROOT_CN="$LDAP_ROOT_CN" \
		--env LDAP_ROOT_DN="$LDAP_ROOT_DN" \
		--env LDAP_ROOT_PASSWD="$LDAP_ROOT_PASSWD" \
		--env LDAP_TECHNICAL_USER_PASSWD="$LDAP_TECHNICAL_USER_PASSWD" \
		--volume "$VOLUME_DB":/var/lib/openldap \
		--volume "$VOLUME_CONFIG":/etc/openldap/slapd.d \
		--detach "$IMAGE" >/dev/null || exit 1
fi

echo -n "Oczekiwanie na gotowość LDAP"
READY=0
for i in $(seq 1 60); do
	if docker exec "$CONTAINER" ldapsearch -x -H ldap://localhost -D "$LDAP_ROOT_DN" -w "$LDAP_ROOT_PASSWD" \
		-b "$LDAP_OLC_SUFFIX" -s base dn >/dev/null 2>&1; then
		READY=1
		break
	fi
	echo -n "."
	sleep 2
done
echo

if [ "$READY" -ne 1 ]; then
	echo "BŁĄD: LDAP nie odpowiada po 2 minutach. Ostatnie wiersze logu:"
	docker logs "$CONTAINER" --tail 30
	exit 1
fi

echo "OpenLDAP działa."
echo "  kontener:   $CONTAINER ($IMAGE)"
echo "  ldap://localhost:$LDAP_PORT, ldaps://localhost:$LDAPS_PORT"
echo "  sufiks:     $LDAP_OLC_SUFFIX"
echo "  admin LDAP: $LDAP_ROOT_DN"
echo "Wpisy startowe:"
docker exec "$CONTAINER" ldapsearch -x -H ldap://localhost -D "$LDAP_ROOT_DN" -w "$LDAP_ROOT_PASSWD" \
	-b "$LDAP_OLC_SUFFIX" -LLL "(|(objectClass=inetOrgPerson)(cn=mrc-*))" dn 2>/dev/null | grep '^dn:'
