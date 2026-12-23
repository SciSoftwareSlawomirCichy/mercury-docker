#!/bin/bash
# Uruchamia przykładowy OpenLDAP do testów deweloperskich. Obraz scisoftware/openldap:2.6.13-ubuntu-26.04 (Ubuntu, pakiet slapd
# z dystrybucji) pochodzi z repozytorium docker-openldap; tu nie jest budowany.
#
# Użycie:
#   openldap-dev-start.sh            pobiera obraz, jeśli go nie ma; tworzy lub uruchamia kontener
#   openldap-dev-start.sh --pull     pobiera obraz ponownie i tworzy kontener od nowa (dane zostają w wolumenach)
#   openldap-dev-start.sh --reset    usuwa kontener i wolumeny (dane LDAP) i tworzy je od nowa
#   openldap-dev-start.sh --stop     zatrzymuje kontener (dane zostają)
#
# Parametry można nadpisać zmiennymi środowiskowymi (wartości domyślne jak w obrazie i w docker-openldap):
#   LDAP_ORG_DC, LDAP_OLC_SUFFIX, LDAP_ROOT_CN, LDAP_ROOT_PASSWD, LDAP_TECHNICAL_USER_PASSWD,
#   LDAP_PORT (389), LDAPS_PORT (636), LDAP_CONTAINER (openldap), LDAP_IMAGE (scisoftware/openldap:2.6.13-ubuntu-26.04),
#   LDAP_IMAGE_SOURCE (skąd pobrać obraz, np. nexus.scisoftware.local:5001/scisoftware/openldap:2.6.13-ubuntu-26.04 przez proxy
#   Docker Hub w Nexusie; pobrany obraz dostaje tag LDAP_IMAGE)

set -o pipefail
# Git Bash na Windows nie może zamieniać ścieżek w poleceniach docker exec.
export MSYS_NO_PATHCONV=1

LDAP_ORG_DC="${LDAP_ORG_DC:-sample}"
LDAP_OLC_SUFFIX="${LDAP_OLC_SUFFIX:-dc=${LDAP_ORG_DC},dc=example,dc=com}"
LDAP_ROOT_CN="${LDAP_ROOT_CN:-Manager}"
LDAP_ROOT_DN="cn=${LDAP_ROOT_CN},${LDAP_OLC_SUFFIX}"
LDAP_ROOT_PASSWD="${LDAP_ROOT_PASSWD:-secret}"
LDAP_TECHNICAL_USER_PASSWD="${LDAP_TECHNICAL_USER_PASSWD:-secret}"
LDAP_PORT="${LDAP_PORT:-389}"
LDAPS_PORT="${LDAPS_PORT:-636}"
CONTAINER="${LDAP_CONTAINER:-openldap}"
IMAGE="${LDAP_IMAGE:-scisoftware/openldap:2.6.13-ubuntu-26.04}"
IMAGE_SOURCE="${LDAP_IMAGE_SOURCE:-$IMAGE}"
# osobne nazwy wolumenów niż dawne ${CONTAINER}_database i ${CONTAINER}_config (inny układ katalogów w obrazie CentOS)
VOLUME_DB="${CONTAINER}_ldap"
VOLUME_CONFIG="${CONTAINER}_slapd-d"

MODE="start"
case "$1" in
	--pull | --rebuild) MODE="pull" ;;
	--reset) MODE="reset" ;;
	--stop) MODE="stop" ;;
	"") ;;
	*) echo "Nieznany parametr: $1"; sed -n '2,12p' "$0"; exit 1 ;;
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

if [ "$MODE" = "pull" ] || ! image_exists; then
	echo "Pobieranie obrazu $IMAGE_SOURCE..."
	pulled=0
	for attempt in 1 2 3; do
		# pierwsze pobranie przez proxy Nexusa bywa wolne, więc ponawiam
		if docker pull "$IMAGE_SOURCE"; then pulled=1; break; fi
		echo "Pobranie nie powiodło się (próba $attempt z 3)."
	done
	if [ "$pulled" -ne 1 ]; then
		echo "BŁĄD: nie udało się pobrać obrazu $IMAGE_SOURCE."
		exit 1
	fi
	[ "$IMAGE_SOURCE" = "$IMAGE" ] || docker tag "$IMAGE_SOURCE" "$IMAGE"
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
		--volume "$VOLUME_DB":/var/lib/ldap \
		--volume "$VOLUME_CONFIG":/etc/ldap/slapd.d \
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
