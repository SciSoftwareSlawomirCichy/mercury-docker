#!/bin/bash
# Wysyłka pakietów wydania do PUBLICZNEGO repozytorium raw (prd). Uruchamia autor.
# Dane logowania: z registry_credentials.txt (HGDB_REGISTRY_PRD_PACKAGES_USER i _PASSWORD) albo ze zmiennych środowiskowych o tych
# samych nazwach (zmienne mają pierwszeństwo). Gdy ich brakuje (albo podano --ask), skrypt pyta o użytkownika i hasło; hasło
# nie jest wypisywane ani zapisywane.
#
# Repozytorium prd (domyślnie z registry_credentials.txt, klucz HGDB_REGISTRY_PRD_PACKAGES):
#   https://nexusrepo.scisoftware.pl/repository/mercury-docker-packages
# Repozytorium jest prywatne (odczyt wymaga logowania): publiczne są tylko gotowe obrazy na Docker Hub, nie pakiety.
# Skrypt sprawdza ochronę: anonimowy odczyt ma zwracać HTTP 401/403 (OK); HTTP 200 oznacza, że pakiety są publiczne (ostrzeżenie).
#
# Wysyła (jak upload-packages.sh, wersje z Dockerfile'i): pakiety instalacyjne serwera (PostgreSQL oraz, jeśli leżą w
# ../mercury-cmd/mercury-install-package/releases, Oracle, MySQL i MSSQL), Apache Tomcat, JDK 17, ehcache-clustered (Terracotta)
# i poi-toolkit. Plik, który już jest w repozytorium (ten sam rozmiar), jest pomijany.
#
# Użycie (z katalogu głównego repozytorium mercury-docker):
#   bash bin/release/publish-packages-prd.sh              # pyta o zgodę, wysyła (dane logowania z pliku lub zmiennych)
#   bash bin/release/publish-packages-prd.sh --ask        # pyta też o użytkownika i hasło (ignoruje plik)
#   bash bin/release/publish-packages-prd.sh --dry-run    # tylko lista plików i sprawdzenie dostępu, bez wysyłki i bez hasła
#   bash bin/release/publish-packages-prd.sh --force      # nadpisuje pliki o tym samym rozmiarze
#   bash bin/release/publish-packages-prd.sh --db "ORACLE MSSQL MYSQL"   # tylko pakiety wskazanych baz (domyślnie wszystkie 4 + pliki pomocnicze)
#   DB_PROVIDERS="POSTGRESQL" bash bin/release/publish-packages-prd.sh   # to samo zmienną: tylko PostgreSQL
set -u
here=$(cd "$(dirname "$0")" && pwd)
. "$here/registry-lib.sh"

dry=0; ask=0; pass=()
while [ $# -gt 0 ]; do
	a="$1"; shift
	case "$a" in
	--dry-run) dry=1; pass+=("$a") ;;
	--ask) ask=1 ;;
	--db) [ $# -gt 0 ] || { echo "BŁĄD: --db wymaga listy baz"; exit 2; }; export DB_PROVIDERS="$1"; shift ;;
	-h | --help) sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
	*) pass+=("$a") ;;
	esac
done

# adres z pliku; gdy brak pliku lub klucza, adres domyślny
default_url="https://nexusrepo.scisoftware.pl/repository/mercury-docker-packages"
url=""
if load_registry_env prd > /dev/null 2>&1; then url="$REG_PACKAGES_URL"; fi
[ -n "$url" ] || url="$default_url"
url=${url%/}

echo "Repozytorium docelowe (PRYWATNE; odczyt wymaga logowania): $url/"
echo "Bazy pakietów instalacyjnych: ${DB_PROVIDERS:-POSTGRESQL ORACLE MYSQL MSSQL}"
echo
echo "Pliki do wysłania (rozmiar; istniejące o tym samym rozmiarze zostaną pominięte):"
"$here/upload-packages.sh" --env prd --url "$url" --dry-run 2>&1 | sed -n 's/^WYSYŁAM /  /p' | sed 's/ -> .*//'
echo
check_protected() { # nazwa pliku -> 0, gdy anonimowy odczyt jest zablokowany
	local c; c=$(curl -s -m 30 -I -o /dev/null -w '%{http_code}' "$url/$1" 2> /dev/null || true)
	case "$c" in
	401 | 403) printf '  %-58s HTTP %s: chroniony (OK)\n' "$1" "$c"; return 0 ;;
	404) printf '  %-58s HTTP 404: brak pliku (odczyt anonimowy nieoceniony)\n' "$1"; return 0 ;;
	*) printf '  %-58s HTTP %s: UWAGA, dostępny anonimowo albo błąd\n' "$1" "${c:-brak}"; return 1 ;;
	esac
}
echo "Kontrola ochrony (odczyt anonimowy ma być zablokowany):"
check_protected "apache-tomcat-9.0.123.tar.gz" || echo "UWAGA: repozytorium może być publicznie czytelne, sprawdź uprawnienia anonimowego użytkownika w Nexusie."
echo

if [ "$dry" -eq 1 ]; then
	echo "Tryb --dry-run: nic nie zostało wysłane."
	exit 0
fi

read -r -p "Wysłać powyższe pliki do repozytorium pakietów (prd)? Wpisz 'tak': " answer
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
echo "Kontrola ochrony po wysyłce (odczyt anonimowy ma być zablokowany):"
fail=0
for f in $("$here/upload-packages.sh" --env prd --url "$url" --dry-run 2>&1 | sed -n 's/^WYSYŁAM \([^ ]*\) .*/\1/p; s/^POMINIĘTO (już jest, [0-9]* B): \(.*\)$/\1/p'); do
	check_protected "$f" || fail=1
done
if [ "$fail" -eq 0 ]; then echo "OK: pakiety wysłane i chronione przed anonimowym odczytem."; else echo "UWAGA: część pakietów dostępna anonimowo (zob. wyżej)."; exit 4; fi
