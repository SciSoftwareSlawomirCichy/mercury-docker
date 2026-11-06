#!/bin/bash
# Migracja katalogu danych PostgreSQL między wersjami głównymi (domyślnie 14 -> 17) metodą dump i odtworzenie (zadanie 232).
#
# Katalog danych PostgreSQL nie jest zgodny między wersjami głównymi, więc po wymianie obrazu bazy z 14 na 17 kontener
# nie wystartuje na starych danych ("database files are incompatible with server"). Skrypt:
#   1. uruchamia tymczasowy kontener starej wersji na STARYM katalogu danych i zapisuje pg_dumpall (role z hasłami i wszystkie
#      bazy) oraz liczby wierszy wszystkich tabel,
#   2. przenosi stary katalog danych na bok (<katalog>.pg14-<czas>; zostaje do wycofania zmian),
#   3. uruchamia tymczasowy kontener nowej wersji (oficjalny obraz postgres, bez skryptów inicjalizacyjnych produktu) na
#      NOWYM, pustym katalogu danych i odtwarza dump,
#   4. porównuje liczby wierszy tabel w starej i nowej bazie, uruchamia vacuumdb --analyze-in-stages (statystyki planera nie
#      są przenoszone przez dump).
# Potem wystarczy uruchomić kompozycję z obrazem nowej wersji na tym samym katalogu danych.
#
# WYMAGANIA: Docker; aplikacje Mercury i inne klienty bazy ZATRZYMANE (np. `docker compose down`); kontener bazy produktu
# niedziałający na tym katalogu; miejsce na dysku na dump i na drugą kopię danych.
#
# Użycie: postgres-migrate.sh --data-dir KATALOG [--backup-dir KATALOG] [--old-image OBRAZ] [--new-image OBRAZ]
#                             [--pgdata-subdir NAZWA] [--yes]
#   --data-dir        katalog hosta zamontowany jako /var/lib/postgresql/data (wolumen postgres-db), np. /opt/mercury/postgres-db
#   --backup-dir      gdzie zapisać dump i raport (domyślnie ./postgres-migration-<czas>)
#   --old-image       obraz starej wersji (domyślnie postgres:14.24)
#   --new-image       obraz nowej wersji (domyślnie postgres:17.11); musi być oficjalnym obrazem postgres lub opartym na nim
#                     bez własnych skryptów inicjalizacji
#   --pgdata-subdir   podkatalog danych w katalogu wolumenu (domyślnie pgdata, jak w kompozycjach: PGDATA=.../data/pgdata)
#   --yes             bez pytania o potwierdzenie
# Kod wyjścia: 0 = migracja udana i liczby wierszy zgodne, 1 = błąd lub różnice liczb wierszy.
set -euo pipefail
export MSYS_NO_PATHCONV=1   # Git Bash na Windowsie nie może zamieniać ścieżek kontenera

data=""; backup=""; old_image="postgres:14.24"; new_image="postgres:17.11"; sub="pgdata"; yes=0
while [ $# -gt 0 ]; do
	case "$1" in
	--data-dir) data="${2%/}"; shift 2 ;;
	--backup-dir) backup="${2%/}"; shift 2 ;;
	--old-image) old_image="$2"; shift 2 ;;
	--new-image) new_image="$2"; shift 2 ;;
	--pgdata-subdir) sub="$2"; shift 2 ;;
	--yes) yes=1; shift ;;
	-h | --help) sed -n '2,29p' "$0"; exit 0 ;;
	*) echo "Nieznany argument: $1"; exit 2 ;;
	esac
done
[ -n "$data" ] || { echo "Podaj --data-dir"; exit 2; }
stamp=$(date +%Y%m%d-%H%M%S)
[ -n "$backup" ] || backup="./postgres-migration-$stamp"
[ -f "$data/$sub/PG_VERSION" ] || { echo "BŁĄD: brak $data/$sub/PG_VERSION (zły katalog danych albo inny podkatalog; --pgdata-subdir)"; exit 1; }
old_ver=$(cat "$data/$sub/PG_VERSION")
echo "== Katalog danych: $data/$sub (PostgreSQL $old_ver)"
echo "== Stary obraz: $old_image, nowy obraz: $new_image, kopia: $backup"
for c in pgmig-old pgmig-new; do
	if docker ps -a --format '{{.Names}}' | grep -qx "$c"; then echo "BŁĄD: istnieje kontener $c (poprzednia próba?); usuń go: docker rm -f $c"; exit 1; fi
done
if [ "$yes" -ne 1 ]; then
	echo "Aplikacje korzystające z bazy muszą być zatrzymane. Stary katalog zostanie przeniesiony na ${data}.pg$old_ver-$stamp."
	read -r -p "Kontynuować? [t/N] " ans
	case "$ans" in t | T | y | Y | tak) ;; *) echo "Przerwano."; exit 1 ;; esac
fi
mkdir -p "$backup"
backup_abs=$(cd "$backup" && pwd)

cleanup() { docker rm -f pgmig-old pgmig-new > /dev/null 2>&1 || true; }
trap cleanup EXIT

wait_ready() { # wait_ready kontener
	for _ in $(seq 1 120); do
		if docker exec "$1" pg_isready -U postgres -h 127.0.0.1 > /dev/null 2>&1; then return 0; fi
		sleep 1
	done
	echo "BŁĄD: PostgreSQL w kontenerze $1 nie wystartował; logi:"; docker logs --tail 30 "$1"; return 1
}

# liczby wierszy wszystkich tabel każdej bazy (do porównania przed i po)
counts() { # counts kontener plik
	local c="$1" out="$2"
	: > "$out"
	local dbs
	dbs=$(docker exec "$c" psql -U postgres -At -c "select datname from pg_database where datallowconn and datname not in ('template0','template1') order by 1")
	for db in $dbs; do
		docker exec "$c" psql -U postgres -d "$db" -At -F ' ' -c "
			select '$db', table_schema || '.' || table_name,
			       (xpath('/row/c/text()', query_to_xml(format('select count(*) as c from %I.%I', table_schema, table_name), false, true, '')))[1]::text
			from information_schema.tables
			where table_type = 'BASE TABLE' and table_schema not in ('pg_catalog', 'information_schema')
			order by 1, 2" >> "$out"
	done
}

echo "== 1/4 Dump ze starej bazy (PostgreSQL $old_ver)"
docker run -d --name pgmig-old -v "$data:/var/lib/postgresql/data" -e "PGDATA=/var/lib/postgresql/data/$sub" -e POSTGRES_PASSWORD=migracja "$old_image" > /dev/null
wait_ready pgmig-old
docker exec pgmig-old psql -U postgres -At -c "select 'Baza: ' || version()"
counts pgmig-old "$backup_abs/liczby-wierszy-stara.txt"
docker exec pgmig-old pg_dumpall -U postgres > "$backup_abs/pg${old_ver}-dumpall.sql"
echo "   dump: $backup_abs/pg${old_ver}-dumpall.sql ($(du -h "$backup_abs/pg${old_ver}-dumpall.sql" | cut -f1)), tabel: $(wc -l < "$backup_abs/liczby-wierszy-stara.txt")"
docker stop -t 120 pgmig-old > /dev/null
docker rm pgmig-old > /dev/null

echo "== 2/4 Przeniesienie starego katalogu danych"
old_dir="${data}.pg${old_ver}-$stamp"
mv "$data" "$old_dir"
mkdir -p "$data"
echo "   stary katalog: $old_dir"

echo "== 3/4 Odtworzenie w nowej bazie"
docker run -d --name pgmig-new -v "$data:/var/lib/postgresql/data" -e "PGDATA=/var/lib/postgresql/data/$sub" -e POSTGRES_PASSWORD=migracja "$new_image" > /dev/null
wait_ready pgmig-new
docker exec pgmig-new psql -U postgres -At -c "select 'Baza: ' || version()"
docker exec -i pgmig-new psql -U postgres -q -v ON_ERROR_STOP=0 -f - < "$backup_abs/pg${old_ver}-dumpall.sql" > "$backup_abs/odtwarzanie.log" 2>&1 || true
# oczekiwany błąd: rola postgres już istnieje (wszystko inne to problem)
unexpected=$(grep -E "ERROR|FATAL" "$backup_abs/odtwarzanie.log" | grep -v 'role "postgres" already exists' || true)
if [ -n "$unexpected" ]; then
	echo "   UWAGA: nieoczekiwane błędy odtwarzania (pełny log: $backup_abs/odtwarzanie.log):"; echo "$unexpected" | head -10 | sed 's/^/     /'
else
	echo "   odtwarzanie bez nieoczekiwanych błędów"
fi

echo "== 4/4 Weryfikacja i statystyki planera"
counts pgmig-new "$backup_abs/liczby-wierszy-nowa.txt"
status=0
if diff "$backup_abs/liczby-wierszy-stara.txt" "$backup_abs/liczby-wierszy-nowa.txt" > "$backup_abs/liczby-wierszy-roznice.txt"; then
	echo "   liczby wierszy wszystkich tabel zgodne ($(wc -l < "$backup_abs/liczby-wierszy-nowa.txt") tabel)"
else
	echo "   RÓŻNICE w liczbach wierszy (plik $backup_abs/liczby-wierszy-roznice.txt):"; head -10 "$backup_abs/liczby-wierszy-roznice.txt" | sed 's/^/     /'
	status=1
fi
[ -z "$unexpected" ] || status=1
docker exec pgmig-new vacuumdb -U postgres --all --analyze-in-stages > "$backup_abs/vacuumdb.log" 2>&1 || echo "   UWAGA: vacuumdb zakończył się błędem (zob. $backup_abs/vacuumdb.log)"
docker stop -t 120 pgmig-new > /dev/null
docker rm pgmig-new > /dev/null

echo
if [ "$status" -eq 0 ]; then
	echo "MIGRACJA UDANA. Dalej: uruchom kompozycję z obrazem nowej wersji na katalogu $data (docker compose pull; docker compose up -d)."
else
	echo "MIGRACJA ZAKOŃCZONA Z UWAGAMI (zob. wyżej). Stary katalog danych jest nietknięty: $old_dir."
fi
echo "Wycofanie: zatrzymaj kompozycję, rm -rf $data, mv $old_dir $data i użyj obrazu starej wersji."
echo "Stary katalog $old_dir i dump usuń dopiero po sprawdzeniu działania systemu."
exit "$status"
