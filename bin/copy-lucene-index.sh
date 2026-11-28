#!/bin/bash
#
# copy-lucene-index.sh - kopiuje indeks Lucene spraw z jednego węzła klastra na pozostałe, bez zatrzymywania węzłów.
#
# Skrypt wykorzystuje mechanizm kopii zapasowej serwera: index-backup na węźle źródłowym, a potem index-restore na każdym
# węźle docelowym z tej samej kopii. Wymaga wspólnego katalogu kopii zamontowanego na lucene/backup we wszystkich węzłach
# (kompozycje docker-compose i chart Helma mają go w wolumenie mercury-lucene-backup). Polecenia mercury-cmd.sh
# wykonuje się wewnątrz kontenera węzła źródłowego (tam jest konfiguracja REST utworzona przy starcie).
#
# Użycie:
#   copy-lucene-index.sh --mode kubectl --namespace mercury-cluster --source node1 --targets node2,node3 \
#                        --user admin [--passwd HASŁO] [--timeout 3600]
#   copy-lucene-index.sh --mode docker --compose-file mercury-three-node-cluster/docker-compose.yml --source node1 \
#                        --targets node2,node3 --user admin
#
# Hasło administratora systemu (rola mrc-sysadmin) można podać opcją --passwd, zmienną HGDB_ADMIN_PASSWD albo wpisać na
# żądanie (bez echa). Nazwy węzłów: node1, node2, node3; kontenery i usługi nazywają się mercury-node1 itd.

set -euo pipefail

MODE=""
NAMESPACE="default"
COMPOSE_FILE=""
SOURCE=""
TARGETS=""
ADMIN_USER="${HGDB_ADMIN_USER:-}"
ADMIN_PASSWD="${HGDB_ADMIN_PASSWD:-}"
TIMEOUT=3600
CMD_DIR="/opt/mercury-3.0/bin"

usage() {
	sed -n '2,/^set -euo/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//' >&2
	exit 2
}

while [ $# -gt 0 ]; do
	case "$1" in
		--mode) MODE="$2"; shift 2 ;;
		--namespace) NAMESPACE="$2"; shift 2 ;;
		--compose-file) COMPOSE_FILE="$2"; shift 2 ;;
		--source) SOURCE="$2"; shift 2 ;;
		--targets) TARGETS="$2"; shift 2 ;;
		--user) ADMIN_USER="$2"; shift 2 ;;
		--passwd) ADMIN_PASSWD="$2"; shift 2 ;;
		--timeout) TIMEOUT="$2"; shift 2 ;;
		--cmd-dir) CMD_DIR="$2"; shift 2 ;;
		-h|--help) usage ;;
		*) echo "Unknown option: $1" >&2; usage ;;
	esac
done

[ -n "$MODE" ] && [ -n "$SOURCE" ] && [ -n "$TARGETS" ] || usage
case "$MODE" in
	kubectl) ;;
	docker) [ -n "$COMPOSE_FILE" ] || { echo "--compose-file is required in the docker mode" >&2; exit 2; } ;;
	*) echo "Unknown mode '$MODE' (kubectl or docker)" >&2; exit 2 ;;
esac
case "$TIMEOUT" in ''|*[!0-9]*) echo "--timeout must be a number of seconds" >&2; exit 2 ;; esac

if [ -z "$ADMIN_USER" ]; then
	read -r -p "Administrator login: " ADMIN_USER
fi
if [ -z "$ADMIN_PASSWD" ]; then
	read -r -s -p "Administrator password: " ADMIN_PASSWD
	echo
fi

# Wykonanie polecenia mercury-cmd.sh w kontenerze węzła źródłowego.
run_cmd() {
	local cmd="$CMD_DIR/mercury-cmd.sh --lang en $*"
	case "$MODE" in
		kubectl) kubectl -n "$NAMESPACE" exec "deploy/mercury-$SOURCE" -- bash -c "$cmd" ;;
		docker) docker compose -f "$COMPOSE_FILE" exec -T "mercury-$SOURCE" bash -c "$cmd" ;;
	esac
}

echo "Backup of the index on $SOURCE..."
OUT=$(run_cmd "index-backup --node $SOURCE --user '$ADMIN_USER' --passwd '$ADMIN_PASSWD' --timeout $TIMEOUT")
echo "$OUT" | grep -vE "^(Starting|Hello|Please press)" || true
BACKUP_ID=$(echo "$OUT" | sed -n 's/.*Backup created: id \([0-9][0-9]*\).*/\1/p' | tail -1)
if [ -z "$BACKUP_ID" ]; then
	echo "ERROR: cannot read the backup id from the output of index-backup." >&2
	exit 1
fi
echo "Backup id: $BACKUP_ID"

IFS=',' read -r -a TARGET_LIST <<< "$TARGETS"
for target in "${TARGET_LIST[@]}"; do
	target="$(echo "$target" | tr -d ' ')"
	[ -n "$target" ] || continue
	echo "Restore of the index on $target from backup $BACKUP_ID..."
	run_cmd "index-restore --node $target --backup-id $BACKUP_ID --user '$ADMIN_USER' --passwd '$ADMIN_PASSWD' --timeout $TIMEOUT" \
		| grep -vE "^(Starting|Hello|Please press)" || true
done
echo "Done: the index of $SOURCE was copied to: $TARGETS"
