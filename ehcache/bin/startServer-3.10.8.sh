#!/bin/bash
# Start serwera Terracotta z kitu Ehcache 3.10.x (zadanie 256, podzadanie 191).
#
# Kit 3.10.x używa dynamicznej konfiguracji zamiast tc-config.xml: serwer startuje w stanie DIAGNOSTIC i wymaga aktywacji klastra
# narzędziem config-tool. Ten skrypt robi to sam, tak żeby kontenery zachowywały się jak dotąd (trzy serwery w jednej grupie:
# jeden aktywny i dwa pasywne, nazwy hostów ehcache-node1..N, zmienne HGDB_NODE i HGDB_NODES):
#   0. Restart kontenera z zachowanym systemem plików (jest repozytorium konfiguracji): serwer startuje z zapisanej konfiguracji
#      i sam wraca do klastra, bez dodatkowych kroków.
#   1. Jeden węzeł (HGDB_NODES=1): serwer startuje z opcją -auto-activate.
#   2. Wiele węzłów, nikt jeszcze nie jest aktywny (start całego klastra): każdy węzeł startuje ze wspólnym plikiem cluster.cfg
#      (lista wszystkich węzłów), a node1 czeka na pozostałe i aktywuje klaster poleceniem activate.
#   3. Wiele węzłów, klaster już działa (np. restart jednego poda, który stracił repozytorium konfiguracji): węzeł usuwa się z topologii
#      (detach, jest wtedy jeszcze wyłączony), startuje jako nowy serwer i dołącza do aktywnego węzła (attach); synchronizacja
#      z aktywnym serwerem odbywa się automatycznie.
# Wspólne parametry (nazwa klastra, pamięć offheap, dzierżawy klientów) można zmienić zmiennymi TC_*.

cd "$EHCACHE_SERVER_HOME" || exit 1

CT="$EHCACHE_KIT_HOME/tools/bin/config-tool.sh"
NODE=${HGDB_NODE:-node1}
NODES=${HGDB_NODES:-1}
IDX=${NODE#node}
CLUSTER=${TC_CLUSTER_NAME:-mercury}
OFFHEAP=${TC_OFFHEAP_RESOURCES:-primary-server-resource:1024MB,secondary-server-resource:96MB}
LEASE=${TC_CLIENT_LEASE_DURATION:-20s}
RECONNECT=${TC_CLIENT_RECONNECT_WINDOW:-120s}
FAILOVER=${TC_FAILOVER_PRIORITY:-availability}
WAIT=${TC_WAIT_SECONDS:-300}
LOGDIR=/opt/terracotta-$NODE-logs
PORT=9410
GROUP_PORT=9430
SELF=ehcache-$NODE
CFG=/tmp/cluster.cfg
SERVER_PID=""
# repozytorium konfiguracji węzła (%H/terracotta/config; %H to katalog domowy użytkownika serwera); istnieje po aktywacji klastra
REPO="$EHCACHE_SERVER_HOME/terracotta/config"

has_repo() { [ -n "$(ls -A "$REPO" 2>/dev/null)" ]; }

log() { echo "[startServer $(date +%H:%M:%S)] $*"; }

port_open() { timeout 2 bash -c "exec 3<>/dev/tcp/$1/$PORT" 2>/dev/null; }

peers() {
	local i
	for i in $(seq 1 "$NODES"); do
		[ "$i" != "$IDX" ] && echo "ehcache-node$i"
	done
}

# Adres węzła, który jest teraz aktywny (pusty, gdy żaden z osiągalnych węzłów nie jest aktywny).
find_active() {
	local p h
	for p in $(peers); do
		port_open "$p" || continue
		h=$("$CT" -connect-timeout 5s -request-timeout 15s diagnostic -connect-to "$p:$PORT" 2>/dev/null |
			awk '/^\[.*@.*\]/ { h=$0; sub(/^\[[^@]*@/, "", h); sub(/:.*/, "", h) } /Node state: ACTIVE/ { print h; exit }')
		if [ -n "$h" ]; then
			echo "$h"
			return 0
		fi
	done
	return 1
}

# Parametry serwera jako jedyny, nowy węzeł (bez wspólnego pliku konfiguracji).
single_args() {
	echo "-name $NODE -hostname $SELF -port $PORT -group-port $GROUP_PORT -cluster-name $CLUSTER -failover-priority $FAILOVER" \
		"-offheap-resources $OFFHEAP -client-lease-duration $LEASE -client-reconnect-window $RECONNECT -log-dir $LOGDIR"
}

# Wspólny plik konfiguracji z listą wszystkich węzłów (identyczny w każdym kontenerze, węzeł rozpoznaje siebie po nazwie hosta).
write_cfg() {
	local i names=""
	for i in $(seq 1 "$NODES"); do
		names="$names${names:+,}node$i"
	done
	{
		echo "cluster-name=$CLUSTER"
		echo "client-lease-duration=$LEASE"
		echo "client-reconnect-window=$RECONNECT"
		echo "failover-priority=$FAILOVER"
		echo "offheap-resources=$OFFHEAP"
		echo "stripe-names=stripe1"
		echo "stripe1:node-names=$names"
		for i in $(seq 1 "$NODES"); do
			echo "node$i:hostname=ehcache-node$i"
			echo "node$i:port=$PORT"
			echo "node$i:group-port=$GROUP_PORT"
			echo "node$i:bind-address=0.0.0.0"
			echo "node$i:group-bind-address=0.0.0.0"
			echo "node$i:log-dir=/opt/terracotta-node$i-logs"
		done
	} > "$CFG"
}

start_server() {
	log "start serwera: bin/start-tc-server.sh $*"
	bin/start-tc-server.sh "$@" &
	SERVER_PID=$!
}

wait_local() {
	local t=0
	until port_open localhost; do
		t=$((t + 2))
		[ "$t" -ge 120 ] && { log "BŁĄD: serwer lokalny nie nasłuchuje na porcie $PORT"; return 1; }
		sleep 2
	done
	sleep 2
}

# Polecenie z ponawianiem: retry <próby> <opóźnienie> polecenie...
retry() {
	local n=$1 d=$2 i
	shift 2
	for i in $(seq 1 "$n"); do
		"$@" && return 0
		log "próba $i/$n nie powiodła się: $1 ${2:-} ${3:-}"
		sleep "$d"
	done
	return 1
}

trap 'log "sygnał zakończenia"; [ -n "$SERVER_PID" ] && kill -TERM "$SERVER_PID" 2>/dev/null; wait "$SERVER_PID" 2>/dev/null; exit 0' TERM INT

echo "**************************"
echo "* Starting Ehcache Server $HGDB_NODE for $HGDB_NODES nodes of Mercury (HgDB) Cluster..."
echo "**************************"
mkdir -p "$LOGDIR"

if has_repo; then
	# restart kontenera z zachowanym systemem plików: serwer sam odczytuje zapisaną konfigurację i wraca do klastra (bez argumentów)
	log "znaleziono repozytorium konfiguracji ($REPO), start z zapisanej konfiguracji"
	start_server
elif [ "$NODES" -le 1 ]; then
	# shellcheck disable=SC2046
	start_server $(single_args) -auto-activate
else
	ACTIVE=$(find_active)
	if [ -n "$ACTIVE" ]; then
		log "klaster '$CLUSTER' już działa (aktywny: $ACTIVE), dołączam węzeł $NODE"
		# węzeł jest jeszcze wyłączony; błąd oznacza tylko, że nie ma go w topologii (pierwsze dołączenie)
		retry 3 5 "$CT" -connect-timeout 10s -request-timeout 60s detach -node "$SELF:$PORT" -from-stripe "$ACTIVE:$PORT" ||
			log "detach pominięty (węzła nie było w topologii)"
		# shellcheck disable=SC2046
		start_server $(single_args)
		wait_local || exit 1
		retry 12 10 "$CT" -connect-timeout 10s -request-timeout 120s attach -node "$SELF:$PORT" -to-stripe "$ACTIVE:$PORT" ||
			log "BŁĄD: nie udało się dołączyć węzła do klastra"
	else
		log "start klastra '$CLUSTER' (węzły: $(seq -s, 1 "$NODES"))"
		write_cfg
		start_server -f "$CFG"
		wait_local || exit 1
		if [ "$IDX" = "1" ]; then
			t=0
			for p in $(peers); do
				until port_open "$p"; do
					t=$((t + 3))
					if [ "$t" -ge "$WAIT" ]; then
						log "BŁĄD: węzeł $p nie wystartował w ${WAIT}s, aktywacja przerwana"
						break 2
					fi
					sleep 3
				done
			done
			sleep 3
			retry 5 10 "$CT" -connect-timeout 10s -request-timeout 120s activate -connect-to "$SELF:$PORT" -cluster-name "$CLUSTER" ||
				log "BŁĄD: aktywacja klastra nie powiodła się"
		else
			log "oczekiwanie na aktywację klastra przez node1"
		fi
	fi
fi

wait "$SERVER_PID"
exit $?
