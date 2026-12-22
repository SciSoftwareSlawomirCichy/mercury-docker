#!/bin/bash
# Wysyłka pakietów wydania do PUBLICZNEGO repozytorium raw (prd). Uruchamia autor.
# Dane logowania: z registry_credentials.txt (HGDB_REGISTRY_PRD_PACKAGES_USER i _PASSWORD) albo ze zmiennych środowiskowych o tych
# samych nazwach (zmienne mają pierwszeństwo). Gdy ich brakuje (albo podano --ask), skrypt pyta o użytkownika i hasło; hasło
# nie jest wypisywane ani zapisywane.
#
# Repozytorium prd (domyślnie z registry_credentials.txt, klucz HGDB_REGISTRY_PRD_PACKAGES):
#   https://nexusrepo.scisoftware.pl/repository/mercury-docker-packages
# Z niego budują obrazy publiczne Dockerfile'e z mercury-docker (zmienna PACKAGES_URL), więc po wysyłce pakiety muszą być
# odczytywalne anonimowo (skrypt sprawdza to na końcu).
#
# Wysyła (jak upload-packages.sh, wersje z Dockerfile'i): pakiet instalacyjny serwera, Apache Tomcat, JDK 17,
# ehcache-clustered (Terracotta) i poi-toolkit. Plik, który już jest w repozytorium (ten sam rozmiar), jest pomijany.
#
# Użycie (z katalogu głównego repozytorium mercury-docker):
#   bash bin/release/publish-packages-prd.sh              # pyta o zgodę, wysyła (dane logowania z pliku lub zmiennych)
#   bash bin/release/publish-packages-prd.sh --ask        # pyta też o użytkownika i hasło (ignoruje plik)
#   bash bin/release/publish-packages-prd.sh --dry-run    # tylko lista plików i sprawdzenie dostępu, bez wysyłki i bez hasła
#   bash bin/release/publish-packages-prd.sh --force      # nadpisuje pliki o tym samym rozmiarze
set -u
here=$(cd "$(dirname "$0")" && pwd)
. "$here/registry-lib.sh"

dry=0; ask=0; pass=()
for a in "$@"; do
	case "$a" in
	--dry-run) dry=1; pass+=("$a") ;;
	--ask) ask=1 ;;
	-h | --help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
	*) pass+=("$a") ;;
	esac
done

# adres z pliku; gdy brak pliku lub klucza, adres domyślny
default_url="https://nexusrepo.scisoftware.pl/repository/mercury-docker-packages"
url=""
if load_registry_env prd > /dev/null 2>&1; then url="$REG_PACKAGES_URL"; fi
[ -n "$url" ] || url="$default_url"
url=${url%/}

echo "Repozytorium docelowe (PUBLICZNE): $url/"
echo
echo "Pliki do wysłania (rozmiar; istniejące o tym samym rozmiarze zostaną pominięte):"
"$here/upload-packages.sh" --env prd --url "$url" --dry-run 2>&1 | sed -n 's/^WYSYŁAM /  /p' | sed 's/ -> .*//'
echo
printf "Dostęp anonimowy do odczytu (potrzebny budującym obrazy z publicznych Dockerfile'i): "
code=$(curl -s -m 20 -I -o /dev/null -w '%{http_code}' "$url/apache-tomcat-9.0.123.tar.gz" 2> /dev/null || true)
case "$code" in
200) echo "tak (HTTP 200 dla istniejącego pliku)" ;;
404) echo "repozytorium odpowiada anonimowo (HTTP 404 dla pliku, którego jeszcze nie ma)" ;;
401 | 403) echo "NIE (HTTP $code): sprawdź w Nexusie, czy repozytorium zezwala na anonimowy odczyt" ;;
*) echo "nieustalony (HTTP ${code:-brak odpowiedzi})" ;;
esac
echo

if [ "$dry" -eq 1 ]; then
	echo "Tryb --dry-run: nic nie zostało wysłane."
	exit 0
fi

read -r -p "Wysłać powyższe pliki do PUBLICZNEGO repozytorium? Wpisz 'tak': " answer
[ "$answer" = "tak" ] || { echo "Przerwano."; exit 1; }

# dane logowania: zmienne środowiskowe, potem plik (REG_PACKAGES_* z load_registry_env); --ask wymusza pytanie
if [ "$ask" -eq 1 ]; then
	HGDB_REGISTRY_PRD_PACKAGES_USER=""; HGDB_REGISTRY_PRD_PACKAGES_PASSWORD=""
else
	: "${HGDB_REGISTRY_PRD_PACKAGES_USER:=${REG_PACKAGES_USER:-}}"
	: "${HGDB_REGISTRY_PRD_PACKAGES_PASSWORD:=${REG_PACKAGES_PASSWORD:-}}"
fi
if [ -z "$HGDB_REGISTRY_PRD_PACKAGES_USER" ]; then
	read -r -p "Użytkownik repozytorium pakietów (prd): " HGDB_REGISTRY_PRD_PACKAGES_USER
fi
if [ -z "$HGDB_REGISTRY_PRD_PACKAGES_PASSWORD" ]; then
	read -r -s -p "Hasło (nie jest wyświetlane): " HGDB_REGISTRY_PRD_PACKAGES_PASSWORD
	echo
fi
echo "Logowanie jako: $HGDB_REGISTRY_PRD_PACKAGES_USER"
if [ -z "$HGDB_REGISTRY_PRD_PACKAGES_USER" ] || [ -z "$HGDB_REGISTRY_PRD_PACKAGES_PASSWORD" ]; then
	echo "BŁĄD: brak użytkownika lub hasła."
	exit 2
fi
export HGDB_REGISTRY_PRD_PACKAGES_USER HGDB_REGISTRY_PRD_PACKAGES_PASSWORD

"$here/upload-packages.sh" --env prd --url "$url" "${pass[@]}"
rc=$?
unset HGDB_REGISTRY_PRD_PACKAGES_PASSWORD
[ "$rc" -eq 0 ] || { echo "Wysyłka zakończona kodem $rc (3 = ograniczenie tempa HTTP 429: odczekaj kilka minut i uruchom ponownie)."; exit "$rc"; }

echo
echo "Kontrola anonimowego odczytu po wysyłce:"
fail=0
for f in $("$here/upload-packages.sh" --env prd --url "$url" --dry-run 2>&1 | sed -n 's/^WYSYŁAM \([^ ]*\) .*/\1/p'); do
	code=$(curl -s -m 30 -I -o /dev/null -w '%{http_code}' "$url/$f" 2> /dev/null || true)
	printf '  %-60s HTTP %s\n' "$f" "${code:-brak}"
	[ "$code" = "200" ] || fail=1
done
if [ "$fail" -eq 0 ]; then echo "OK: wszystkie pakiety są dostępne anonimowo."; else echo "UWAGA: nie wszystkie pakiety są dostępne anonimowo (zob. wyżej)."; exit 4; fi
