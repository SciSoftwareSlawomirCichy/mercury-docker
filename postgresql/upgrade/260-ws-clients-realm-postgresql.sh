#!/bin/bash
#
# Zadanie 260: uzupełnienie istniejącej instalacji (PostgreSQL) o dane, które nowa instalacja dostaje ze skryptów
# docker-entrypoint-initdb.d (02, 04). Skrypt można uruchamiać wielokrotnie: niczego nie nadpisuje.
#
#   - baza realmu (mercury-ldap): konto technicznego klienta `lu2hgdb` (bez możliwości logowania hasłem: hash z samych zer)
#     z rolami mrc-user i mrc-admin;
#   - baza danych (mercury-db): wiersze tabeli SystemUser (igo_adm_users) dla `lu2hgdb` i `admin` (id -1 i -2).
#
# Tabelę klientów com_ws_clients tworzy serwer przy starcie (hibernate.hbm2ddl.auto=update, tak jest w obrazie Docker).
# Przy innej konfiguracji (hbm2ddl wyłączone) użyj skryptu mercury/db/common/01_ws_clients_postgresql.sql na bazie "common".
# Klientów serwera (admin, lu2hgdb-load) tworzy przy pierwszym starcie WsClientBootstrap z mercury.ws.security.bootstrapClients
# (token trafia do pliku ws-clients-bootstrap.txt w katalogu konfiguracji), albo ręcznie strona "WS clients" w GUI.
#
# Użycie: PGHOST=... PGPORT=5432 PGUSER=mercury PGPASSWORD=... ./260-ws-clients-realm-postgresql.sh
# Nazwy baz: LDAP_DB (domyślnie mercury-ldap), DATA_DB (domyślnie mercury-db).

set -e
LDAP_DB="${LDAP_DB:-mercury-ldap}"
DATA_DB="${DATA_DB:-mercury-db}"
PSQL=(psql -v ON_ERROR_STOP=1 -X -q)

echo "Realm ($LDAP_DB): konto lu2hgdb i role"
"${PSQL[@]}" -d "$LDAP_DB" <<'SQL'
insert into MRC_LDAP_INT_USERS (user_name, full_name, passwd, expiry_date)
select 'lu2hgdb', 'Konto techniczne lu2hgdb-load (import danych testowych)', '0000000000000000000000000000000000000000', 2004682620000
where not exists (select 1 from MRC_LDAP_INT_USERS where user_name = 'lu2hgdb');

insert into MRC_LDAP_INT_ROLES_MAP (paricipant_name, paricipant_type, role_name)
select v.n, 'U', v.r from (values ('lu2hgdb','mrc-user'), ('lu2hgdb','mrc-admin')) as v(n, r)
where exists (select 1 from MRC_LDAP_INT_USERS where user_name = v.n)
  and not exists (select 1 from MRC_LDAP_INT_ROLES_MAP m where m.paricipant_name = v.n and m.paricipant_type = 'U' and m.role_name = v.r);
SQL

echo "Dane ($DATA_DB): SystemUser lu2hgdb i admin"
"${PSQL[@]}" -d "$DATA_DB" <<'SQL'
insert into public.igo_adm_users (id, fullname, is_active, is_technical, locale, time_zone, username)
select v.id, v.fullname, true, v.tech, 'en_PL', 'Europe/Warsaw', v.username
from (values (-1::int8, 'lu2hgdb-load', true, 'lu2hgdb'),
             (-2::int8, 'Domyślny administrator systemowy', false, 'admin')) as v(id, fullname, tech, username)
where not exists (select 1 from public.igo_adm_users u where u.username = v.username or u.id = v.id);
SQL
echo "Gotowe."
