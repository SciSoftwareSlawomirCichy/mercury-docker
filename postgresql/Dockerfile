# https://hub.docker.com/_/postgres
# Wersja główna PostgreSQL 17 (zadanie 232; PostgreSQL 14 kończy wsparcie 2026-11-12). Katalog danych nie jest zgodny między
# wersjami głównymi: istniejące instalacje wymagają migracji (zob. README.md w tym katalogu).
ARG POSTGRES_VERSION=17.11
FROM postgres:${POSTGRES_VERSION}

# dla tej DB kontener przy pierwszym uruchomieniu utworzy schematy
ENV POSTGRES_DB postgres
ENV HGDB_USER_PASSWORD mercury01


# And any .sql file found in this path will be executed
COPY docker-entrypoint-initdb.d/01-init-mercury-databases.sql /docker-entrypoint-initdb.d/01-init-mercury-databases.sql
COPY docker-entrypoint-initdb.d/02-init-ldap-tables.sql /docker-entrypoint-initdb.d/02-init-ldap-tables.sql
COPY docker-entrypoint-initdb.d/03-init-activemq-tables.sql /docker-entrypoint-initdb.d/03-init-activemq-tables.sql
COPY docker-entrypoint-initdb.d/04-init-igo_adm_tables.sql /docker-entrypoint-initdb.d//04-init-igo_adm_tables.sql

# If you want to execute .sh scripts, you can also provide them in the /docker-entrypoint-initdb.d/ directory.
COPY docker-entrypoint-initdb.d/00_setEnv.sh /docker-entrypoint-initdb.d/00_setEnv.sh
RUN chmod a+w /docker-entrypoint-initdb.d/01-init-mercury-databases.sql
