#!/bin/bash
# Test dymny kompozycji mercury-docker (procedura wydania 211a). Uruchamiać na maszynie z Dockerem.
#
# Kompozycje montują dane z katalogów na hoście (wolumeny z `device:`, np. /d/mercury/postgres-db), więc `down -v` ich
# nie czyści, a skrypty inicjalizacyjne PostgreSQL i OpenLDAP uruchamiają się tylko na pustych katalogach. Dlatego test
# ZAWSZE pracuje na izolowanej kopii kompozycji: katalogi danych są przepisywane na <data-root>/<nazwa wolumenu>
# (domyślnie obok oryginalnych, z końcówką -smoke, np. /d/mercury-smoke), a po teście usuwane. Oryginalne dane
# (np. /d/mercury) nie są używane ani zmieniane.
#
# Startuje kompozycję, czeka na odpowiedź serwera i sprawdza:
#   1. wszystkie kontenery kompozycji działają (bez Exited/Restarting),
#   2. GET <baza>/rest/openapi.json zwraca 200 BEZ tokenu (obserwacja 88: wzorzec /rest/service/** w konfiguracji),
#   3. punkt tokenu <baza>/rest/token odpowiada (200/400/401/403; 404 i 5xx to błąd),
#   4. w logach nie ma błędów krytycznych (InvalidServerStoreConfigurationException, NoClassDefFoundError,
#      ClassNotFoundException, "Context initialization failed", "Initialize failed"),
#   5. w logu Terracotty nie ma błędów zasobów (OffHeap, "Unable to allocate"),
#   5b. gdy ustawiono CMIS_OAUTH_CLIENT_ID i CMIS_OAUTH_CLIENT_SECRET: CMIS z Basic zwraca 200, bez uwierzytelnienia 401,
#   6. kompozycje wielowęzłowe: do kolejki każdego węzła (Consumer.<węzeł>.VirtualTopic.mrc-heartbeat-registry-changes)
#      docierają heartbeaty (wstawione i odebrane > 0; konsola ActiveMQ, obserwacja 149). Brak heartbeatów oznacza,
#      że węzły nie widzą się nawzajem i kilka z nich ogłasza się masterem indeksu Lucene. Zmienne kompozycji bierze
#      z .env albo z mercury-hgdb.env (kopiowanego do izolowanej kopii).
#
# Użycie: smoke-test.sh [--compose katalog] [--data-root katalog] [--port-offset N] [--base URL] [--wait sekundy]
#                       [--keep] [--registry host:port]
#   --port-offset N   dodaje N do portów hosta publikowanych przez kompozycję (żeby nie kolidować z działającymi usługami,
#                     np. 10000: 8080 -> 18080); portów zapisanych zmienną (np. "${HGDB_URL_PORT}:443") nie przesuwa
#   --base URL        adres bazowy usługi (…/mercury-ws-app); domyślnie z portu opublikowanego dla mercury-node1
#   --keep            nie zatrzymuje kompozycji i nie usuwa danych po teście
#   --registry        prefiks rejestru obrazów (HGDB_REGISTRY), np. nexus.scisoftware.local:5000
# Kod wyjścia: 0 = wszystko w porządku, 1 = wykryto błąd, 2 = zły sposób użycia.

set -u
here=$(cd "$(dirname "$0")" && pwd)
compose_dir="$here/../../mercury-single-node"
data_root=""; offset=0; base=""; wait_s=240; keep=0
while [ $# -gt 0 ]; do
	case "$1" in
	--compose) compose_dir="$2"; shift 2 ;;
	--data-root) data_root="$2"; shift 2 ;;
	--port-offset) offset="$2"; shift 2 ;;
	--base) base="$2"; shift 2 ;;
	--wait) wait_s="$2"; shift 2 ;;
	--keep) keep=1; shift ;;
	--registry) export HGDB_REGISTRY="${2%/}/"; shift 2 ;;
	-h | --help) sed -n '2,29p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
	*) echo "Nieznana opcja: $1"; exit 2 ;;
	esac
done
[ -d "$compose_dir" ] || { echo "BŁĄD: brak katalogu $compose_dir"; exit 2; }
compose_dir=$(cd "$compose_dir" && pwd)
# adres bazowy: bez --base zostaje ustalony po starcie kompozycji z portu opublikowanego dla mercury-node1 (w kompozycjach
# wielowęzłowych nie jest to 8080 + przesunięcie, np. trójwęzłowa publikuje węzeł 1 na 28080); wartość poniżej to tylko zapas
base_given=1
[ -n "$base" ] || { base_given=0; base="http://localhost:$((8080 + offset))/mercury-ws-app"; }

# izolowana kopia kompozycji
work=$(mktemp -d)
cp -r "$compose_dir" "$work/mercury-smoke"
cd "$work/mercury-smoke" || exit 2
compose_file=docker-compose.yml
# kompozycje wielowęzłowe nie mają wartości domyślnych zmiennych (mercury-hgdb.env); własny .env autora ma pierwszeństwo
if [ ! -f .env ] && [ -f mercury-hgdb.env ]; then cp mercury-hgdb.env .env; fi
# token klastra (SECURITY_TOKEN) jest wymagany przez kontener Mercury (bez niego kontener kończy start błędem); wzorcowy plik ma go pusty,
# więc w izolowanej kopii generuję losowy (nie trafia do repozytorium)
if [ -f .env ] && grep -q '^SECURITY_TOKEN=[[:space:]]*$' .env; then
	token=$("$here/../generate-security-token.sh") && [ -n "$token" ] || { echo "BŁĄD: nie udało się wygenerować SECURITY_TOKEN"; exit 2; }
	sed -i "s/^SECURITY_TOKEN=.*/SECURITY_TOKEN=$token/" .env
fi

# katalogi danych: device -> <data-root>/<nazwa wolumenu>
first_device=$(sed -n 's/^ *device: *\([^ \r]*\).*/\1/p' "$compose_file" | head -1)
if [ -n "$first_device" ] && [ -z "$data_root" ]; then
	# dwa pierwsze składniki ścieżki (np. /d/mercury z /d/mercury/nginx/conf) + -smoke
	data_root="$(echo "$first_device" | cut -d/ -f1-3)-smoke"
fi
created_root=0
if [ -n "$data_root" ]; then
	if [ -e "$data_root" ] && [ -n "$(ls -A "$data_root" 2>/dev/null)" ]; then
		echo "BŁĄD: katalog danych testu $data_root już istnieje i nie jest pusty; usuń go albo podaj inny --data-root"
		rm -rf "$work"
		exit 2
	fi
	[ -e "$data_root" ] || created_root=1
	awk -v root="$data_root" '
		/^volumes:/ { in_vol = 1 } /^[a-z]/ && !/^volumes:/ { in_vol = 0 }
		in_vol && /^  [a-zA-Z0-9_-]+:[ \t\r]*$/ { name = $1; sub(/:$/, "", name) }
		in_vol && /^ *device:/ { match($0, /^ */); printf "%sdevice: %s/%s\n", substr($0, 1, RLENGTH), root, name; next }
		{ print }' "$compose_file" > compose.tmp && mv compose.tmp "$compose_file"
	for name in $(sed -n 's#^ *device: *'"$data_root"'/\([^ \r]*\).*#\1#p' "$compose_file"); do mkdir -p "$data_root/$name"; done
fi

# przesunięcie portów hosta
if [ "$offset" -ne 0 ]; then
	awk -v off="$offset" '
		/^ +- "[0-9]+:[0-9]+"/ { match($0, /"[0-9]+:/); h = substr($0, RSTART + 1, RLENGTH - 2) + off; sub(/"[0-9]+:/, "\"" h ":"); print; next }
		{ print }' "$compose_file" > compose.tmp && mv compose.tmp "$compose_file"
fi

failures=0
fail() { echo "BŁĄD: $*"; failures=$((failures + 1)); }
ok() { echo "OK:   $*"; }
cleanup() {
	if [ "$keep" -eq 0 ]; then
		docker compose down -v >/dev/null 2>&1
		[ "$created_root" -eq 1 ] && [ -n "$data_root" ] && rm -rf "$data_root"
		cd / && rm -rf "$work"
	else
		echo "== --keep: kompozycja działa (projekt z katalogu $work/mercury-smoke), dane testu: ${data_root:-brak}"
	fi
}
trap cleanup EXIT

echo "== izolowana kopia: $work/mercury-smoke, dane: ${data_root:-bez woluminów hosta}, przesunięcie portów: $offset"
echo "== start kompozycji"
docker compose up -d || { echo "BŁĄD: docker compose up nie powiódł się"; exit 1; }
if [ "$base_given" -eq 0 ]; then
	node_port=$(docker compose port mercury-node1 8080 2>/dev/null | sed 's/.*://' | tr -d '\r')
	if [ -n "$node_port" ]; then
		base="http://localhost:$node_port/mercury-ws-app"
		echo "== port węzła mercury-node1 (8080 w kontenerze): $node_port"
	else
		echo "UWAGA: nie ustaliłem opublikowanego portu 8080 usługi mercury-node1, używam $base (podaj --base)"
	fi
fi

echo "== czekam do ${wait_s} s na odpowiedź ${base}/rest/openapi.json"
code=000
for _ in $(seq 1 $((wait_s / 5))); do
	code=$(curl -s -m 5 -o /dev/null -w '%{http_code}' "${base}/rest/openapi.json")
	[ "$code" = "200" ] && break
	sleep 5
done

# 1. kontenery
bad=$(docker compose ps -a --format '{{.Name}} {{.State}}' | grep -i -E "exited|restarting|dead" || true)
if [ -n "$bad" ]; then fail "kontenery w złym stanie: $(echo "$bad" | tr '\n' ';')"; else ok "wszystkie kontenery działają"; fi

# 2. openapi.json bez tokenu
if [ "$code" = "200" ]; then ok "/rest/openapi.json bez tokenu: 200"; else fail "/rest/openapi.json bez tokenu: HTTP $code (oczekiwano 200; sprawdź wzorzec /rest/service/** w konfiguracji zabezpieczeń)"; fi

# 3. punkt tokenu
tcode=$(curl -s -m 10 -o /dev/null -w '%{http_code}' -X POST "${base}/rest/token" -d 'grant_type=password')
case "$tcode" in
200 | 400 | 401 | 403) ok "/rest/token odpowiada (HTTP $tcode przy braku danych logowania)" ;;
*) fail "/rest/token: HTTP $tcode (oczekiwano 200/400/401/403)" ;;
esac

# 3b. funkcjonalnie: token (użytkownik z mapy ról, zakres z mrc-sysadmin) i wywołanie usługi chronionej (LDAP, role, OAuth, REST)
sql="$compose_dir/../postgresql/docker-entrypoint-initdb.d/02-init-ldap-tables.sql"
if [ -f "$sql" ]; then
	secret=$(sed -n "s/.*'GIUSoapUIClient', '\([^']*\)'.*/\1/p" "$sql" | head -1)
	resp=$(curl -s -m 30 -X POST "${base}/rest/token" --data-urlencode grant_type=password \
		--data-urlencode "username=${SMOKE_USER:-admin}" --data-urlencode "password=${SMOKE_PASSWORD:-admin}" \
		--data-urlencode "scope=mrc-user,mrc-sysadmin" --data-urlencode client_id=GIUSoapUIClient \
		--data-urlencode "client_secret=$secret")
	token=$(echo "$resp" | sed -n 's/.*"access_token" *: *"\([^"]*\)".*/\1/p')
	if [ -z "$token" ]; then
		fail "token OAuth (użytkownik ${SMOKE_USER:-admin}, zakres mrc-user,mrc-sysadmin) nie został wydany: $(echo "$resp" | sed 's/"[a-z_]*token" *: *"[^"]*"//g' | cut -c1-160)"
	else
		ok "token OAuth wydany (zakres mrc-user,mrc-sysadmin)"
		scode=$(curl -s -m 30 -o /dev/null -w '%{http_code}' -X POST "${base}/rest/service/TypeCodeRest/findAll" \
			-H 'Content-Type: application/json;charset=UTF-8' -H "Authorization: Bearer $token" -d '{"context":{"userName":"admin"}}')
		ncode=$(curl -s -m 30 -o /dev/null -w '%{http_code}' -X POST "${base}/rest/service/TypeCodeRest/findAll" \
			-H 'Content-Type: application/json;charset=UTF-8' -d '{}')
		[ "$scode" = "200" ] && ok "usługa REST z tokenem: 200" || fail "usługa REST z tokenem: HTTP $scode (oczekiwano 200)"
		[ "$ncode" = "401" ] && ok "usługa REST bez tokenu: 401" || fail "usługa REST bez tokenu: HTTP $ncode (oczekiwano 401)"
	fi
fi

# 3b2. CMIS z uwierzytelnianiem Basic (obserwacja 152): sprawdzane tylko, gdy kompozycja dostała klienta OAuth
# (CMIS_OAUTH_CLIENT_ID i CMIS_OAUTH_CLIENT_SECRET ze środowiska powłoki albo z .env). Bez nich w obrazie obowiązuje
# klient domyślny GIUPortalClient, ale test go nie zna, więc sprawdzenie jest pomijane.
cmis_id="${CMIS_OAUTH_CLIENT_ID:-$(sed -n 's/^CMIS_OAUTH_CLIENT_ID=//p' .env 2>/dev/null | tr -d '\r')}"
cmis_secret="${CMIS_OAUTH_CLIENT_SECRET:-$(sed -n 's/^CMIS_OAUTH_CLIENT_SECRET=//p' .env 2>/dev/null | tr -d '\r')}"
if [ -n "$cmis_id" ] && [ -n "$cmis_secret" ]; then
	ccode=$(curl -s -m 30 -o /dev/null -w '%{http_code}' -u "${SMOKE_USER:-admin}:${SMOKE_PASSWORD:-admin}" \
		"${base}/browser/documents/root?cmisselector=object&succinct=true")
	ncode=$(curl -s -m 30 -o /dev/null -w '%{http_code}' "${base}/browser/documents/root?cmisselector=object&succinct=true")
	[ "$ccode" = "200" ] && ok "CMIS z uwierzytelnianiem Basic: 200" || fail "CMIS z uwierzytelnianiem Basic: HTTP $ccode (oczekiwano 200; sprawdź CMIS_OAUTH_CLIENT_ID i CMIS_OAUTH_CLIENT_SECRET)"
	[ "$ncode" = "401" ] && ok "CMIS bez uwierzytelnienia: 401" || fail "CMIS bez uwierzytelnienia: HTTP $ncode (oczekiwano 401)"
else
	echo "POMINIĘTO: kontrola CMIS Basic (brak CMIS_OAUTH_CLIENT_ID i CMIS_OAUTH_CLIENT_SECRET)"
fi

# 3c. klaster: heartbeaty węzłów docierają do kolejek Virtual Topic (obserwacja 149)
nodes=$(grep -c '^  mercury-node[0-9]*:' "$compose_file")
if [ "$nodes" -gt 1 ]; then
	# konsola ActiveMQ przyjmuje tylko żądania z loopbacku (InetAccessHandler w jetty.xml, zadanie 260), więc pytam ją z wnętrza kontenera
	mq_queues() { docker compose exec -T activemq curl -s -m 10 -u "$mq_user:$mq_pw" http://127.0.0.1:8161/admin/xml/queues.jsp 2>/dev/null; }
	mq_user=$(sed -n 's/^MQ_ADMIN_USER=//p' .env 2>/dev/null | tr -d '\r'); mq_user=${mq_user:-admin}
	mq_pw=$(sed -n 's/^MQ_ADMIN_PASSWORD=//p' .env 2>/dev/null | tr -d '\r')
	if ! docker compose exec -T activemq true >/dev/null 2>&1; then
		fail "kontener activemq nie odpowiada (kontrola heartbeatów węzłów)"
	else
		for i in $(seq 1 "$nodes"); do
			name=$(sed -n "s/^HGDB_NODE_$i=//p" .env 2>/dev/null | tr -d '\r'); name=${name:-node$i}
			q="Consumer.$name.VirtualTopic.mrc-heartbeat-registry-changes"
			enq=0; deq=0
			for _ in $(seq 1 18); do
				stats=$(mq_queues | tr -d '\n\r' \
					| grep -o "<queue name=\"$q\">[^<]*<stats[^>]*>")
				enq=$(echo "$stats" | sed -n 's/.*enqueueCount="\([0-9]*\)".*/\1/p'); enq=${enq:-0}
				deq=$(echo "$stats" | sed -n 's/.*dequeueCount="\([0-9]*\)".*/\1/p'); deq=${deq:-0}
				[ "$enq" -gt 0 ] && [ "$deq" -gt 0 ] && break
				sleep 5
			done
			if [ "$enq" -gt 0 ] && [ "$deq" -gt 0 ]; then
				ok "heartbeaty węzła $name dochodzą (kolejka $q: wstawione $enq, odebrane $deq)"
			else
				fail "do kolejki $q nie docierają heartbeaty (wstawione $enq, odebrane $deq): węzły nie widzą się nawzajem, a Virtual Topic nie jest skonfigurowany w ActiveMQ (zob. obserwacja 149)"
			fi
		done
	fi
fi

# 4 i 5. logi
logs=$(mktemp)
docker compose logs --no-color > "$logs" 2>&1
pattern="InvalidServerStoreConfigurationException|NoClassDefFoundError|ClassNotFoundException|Context initialization failed|Initialize failed"
critical=$(grep -a -c -E "$pattern" "$logs")
if [ "$critical" -gt 0 ]; then
	fail "w logach $critical wpisów błędów krytycznych, pierwsze:"
	grep -a -m5 -E "$pattern" "$logs" | cut -c1-240
else
	ok "brak błędów krytycznych w logach"
fi
tcerr=$(grep -a -c -i -E "unable to allocate|OffHeapResourceExceeded|out of (off-?heap )?memory" "$logs")
if [ "$tcerr" -gt 0 ]; then fail "w logach $tcerr wpisów o braku pamięci Terracotty (zwiększ primary-server-resource)"; else ok "brak błędów zasobów Terracotty"; fi
rm -f "$logs"

echo "== wynik: błędy=$failures"
[ "$failures" -eq 0 ]
