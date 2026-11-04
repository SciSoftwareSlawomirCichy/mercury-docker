#!/bin/bash
# Test dymny kompozycji mercury-docker (procedura wydania 211a). Uruchamiać na maszynie z Dockerem (np. devops-box-01).
#
# Startuje wskazaną kompozycję (domyślnie mercury-single-node), czeka na odpowiedź serwera i sprawdza:
#   1. wszystkie kontenery kompozycji działają (bez Exited/Restarting),
#   2. GET <baza>/rest/openapi.json zwraca 200 BEZ tokenu (obserwacja 88: wzorzec /rest/service/** w konfiguracji),
#   3. punkt tokenu <baza>/rest/token odpowiada (400/401 przy braku danych jest poprawne; 404 i 5xx to błąd),
#   4. w logach serwera nie ma błędów krytycznych (InvalidServerStoreConfigurationException, NoClassDefFoundError,
#      ClassNotFoundException, "Context initialization failed", "Initialize failed"),
#   5. w logu Terracotty nie ma błędów zasobów (OffHeap, "Unable to allocate").
# Kończy kompozycję (docker compose down), chyba że podano --keep.
#
# Użycie: smoke-test.sh [--compose katalog] [--base http://localhost:8080/mercury-ws-app] [--wait sekundy] [--keep]
#                       [--registry host:port]   (ustawia HGDB_REGISTRY dla pobierania obrazów z Nexusa)
# Kod wyjścia: 0 = wszystko w porządku, 1 = wykryto błąd, 2 = zły sposób użycia.

set -u
here=$(cd "$(dirname "$0")" && pwd)
compose_dir="$here/../../mercury-single-node"
base="http://localhost:8080/mercury-ws-app"
wait_s=240; keep=0
while [ $# -gt 0 ]; do
	case "$1" in
	--compose) compose_dir="$2"; shift 2 ;;
	--base) base="$2"; shift 2 ;;
	--wait) wait_s="$2"; shift 2 ;;
	--keep) keep=1; shift ;;
	--registry) export HGDB_REGISTRY="${2%/}/"; shift 2 ;;
	-h | --help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
	*) echo "Nieznana opcja: $1"; exit 2 ;;
	esac
done
cd "$compose_dir" || { echo "BŁĄD: brak katalogu $compose_dir"; exit 2; }

failures=0
fail() { echo "BŁĄD: $*"; failures=$((failures + 1)); }
ok() { echo "OK:   $*"; }

echo "== start kompozycji w $(pwd)"
docker compose up -d || { echo "BŁĄD: docker compose up nie powiódł się"; exit 1; }
[ "$keep" -eq 1 ] || trap 'docker compose down >/dev/null 2>&1' EXIT

echo "== czekam do ${wait_s} s na odpowiedź ${base}/rest/openapi.json"
code=000
for _ in $(seq 1 $((wait_s / 5))); do
	code=$(curl -s -m 5 -o /dev/null -w '%{http_code}' "${base}/rest/openapi.json")
	[ "$code" = "200" ] && break
	sleep 5
done

# 1. kontenery
bad=$(docker compose ps --format '{{.Name}} {{.State}}' | grep -i -E "exited|restarting|dead" || true)
if [ -n "$bad" ]; then fail "kontenery w złym stanie: $(echo "$bad" | tr '\n' ';')"; else ok "wszystkie kontenery działają"; fi

# 2. openapi.json bez tokenu
if [ "$code" = "200" ]; then ok "/rest/openapi.json bez tokenu: 200"; else fail "/rest/openapi.json bez tokenu: HTTP $code (oczekiwano 200; sprawdź wzorzec /rest/service/** w konfiguracji zabezpieczeń)"; fi

# 3. punkt tokenu
tcode=$(curl -s -m 10 -o /dev/null -w '%{http_code}' -X POST "${base}/rest/token" -d 'grant_type=password')
case "$tcode" in
400 | 401 | 403) ok "/rest/token odpowiada (HTTP $tcode przy braku danych logowania)" ;;
*) fail "/rest/token: HTTP $tcode (oczekiwano 400/401/403)" ;;
esac

# 4 i 5. logi
mkdir -p "${TMPDIR:-/tmp}" && logs=$(mktemp)
docker compose logs --no-color > "$logs" 2>&1
critical=$(grep -a -c -E "InvalidServerStoreConfigurationException|NoClassDefFoundError|ClassNotFoundException|Context initialization failed|Initialize failed" "$logs")
if [ "$critical" -gt 0 ]; then
	fail "w logach $critical wpisów błędów krytycznych, pierwsze:"
	grep -a -m5 -E "InvalidServerStoreConfigurationException|NoClassDefFoundError|ClassNotFoundException|Context initialization failed|Initialize failed" "$logs" | cut -c1-240
else
	ok "brak błędów krytycznych w logach"
fi
tcerr=$(grep -a -c -i -E "unable to allocate|OffHeapResourceExceeded|out of (off-?heap )?memory" "$logs")
if [ "$tcerr" -gt 0 ]; then fail "w logach $tcerr wpisów o braku pamięci Terracotty (zwiększ primary-server-resource)"; else ok "brak błędów zasobów Terracotty"; fi
rm -f "$logs"

echo "== wynik: błędy=$failures"
[ "$failures" -eq 0 ]
