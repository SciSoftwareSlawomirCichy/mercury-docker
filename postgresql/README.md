# PostgreSQL

PostgreSQL is a powerful, open source object-relational database.
You can read about that product on page [https://www.postgresql.org/](https://www.postgresql.org/).

## About project

The image definition basing on the official image of product available on DockerHub: [PostgreSQL](https://hub.docker.com/_/postgres).

The image defined in this project is a part of docker composes:
- [mercury-single-node](../mercury-single-node) - compose of single node cluster of IBPM Mercury (HgDB).
- [mercury-two-node-cluster](../mercury-two-node-cluster) - compose of two-nodes cluster of IBPM Mercury (HgDB).
- [mercury-three-node-cluster](../mercury-three-node-cluster) - compose of three-nodes cluster of IBPM Mercury (HgDB).

The compose of IBPM Mercury (HgDB) cluster requires that the necessary databases to be initialized in the PostgreSQL engine. Thus, after starting the container, four databases will be created and loaded with predefined data:

- mercury-db - main database where are stored cases data.
- mercury-ldap - database for supporting authentication and authorization of users.
- mercury-common - database required for internal processes running in Mercury engine. 
- mercury-activemq - database supporting the queues in Apache ActiveMQ engine.

When initializing the database, the user ``mercury`` will be created with password defined in environment variable ``HGDB_USER_PASSWORD`` (default value ``mercury01``).

## PostgreSQL version

The image is based on **PostgreSQL 17** (`ARG POSTGRES_VERSION`, default `17.11`). To build the image on another version use the build argument:

```
docker build --build-arg POSTGRES_VERSION=17.11 -f Dockerfile -t ibpm/postgres:mercury-hgdb-3.0 .
```

PostgreSQL 14 (the base of the images published before Mercury 3.0.4.20) ends its community support on 2026-11-12. The JDBC drivers used by the images are PostgreSQL JDBC 42.7.14 (the server image and `mercury-cmd` in the image, Apache ActiveMQ).

## Upgrading the data from PostgreSQL 14

**The data directory of PostgreSQL is not compatible between major versions.** The new image started on a data directory created by PostgreSQL 14 does not start (`database files are incompatible with server`). Migrate the data **before** the first start of the composition on the new images. The script [`bin/postgres-migrate.sh`](../bin/postgres-migrate.sh) migrates a directory of data with the dump and restore method.

What the script does:

1. starts a temporary container of the old version on the old data directory and saves `pg_dumpall` (roles with passwords and all databases) and the number of rows of every table,
2. moves the old data directory aside (`<directory>.pg14-<time>`, it stays for rollback),
3. starts a temporary container of the new version (the official `postgres` image, without the initialization scripts of the product) on a new empty directory and restores the dump,
4. compares the numbers of rows of all tables in the old and the new database and runs `vacuumdb --all --analyze-in-stages` (the dump does not carry planner statistics).

Procedure for the compositions of this repository (the volume `postgres-db` is a directory of the host):

1. **Back up** the directory of the data (a copy of the directory with the composition stopped is the safest backup) and note the version of the images in use.
2. **Stop the whole composition**: `docker compose down` (no application may use the database).
3. **Run the script** (as a user who can rename the data directory, e.g. `root` on Linux):
   ```
   ./bin/postgres-migrate.sh --data-dir /opt/mercury/postgres-db --backup-dir /opt/mercury/postgres-migration
   ```
   The script pulls `postgres:14.24` and `postgres:17.11` when they are missing (options `--old-image`, `--new-image`, `--pgdata-subdir`). The exit code `0` means that the restore had no unexpected errors and the row counts of all tables are equal.
4. **Update the composition** to the new images (`docker compose pull`, then `docker compose up -d`). The composition keeps the same data directory.
5. **Check** the system: a login, a read and a write through REST, `docker compose exec postgres-db psql -U postgres -c "select version()"`.
6. **After the retention period** delete the old data directory (`<directory>.pg14-<time>`) and the dump from the backup directory.

Rollback: stop the composition, delete the new data directory, move the old one back (`<directory>.pg14-<time>` to `<directory>`) and start the composition on the images of the old version.

Notes:

- The time of the unavailability of the system is the time of the dump and the restore, so it depends on the size of the database (a database with 145 thousand rows of the index archive and the test data takes seconds; for a database of tens of gigabytes consider `pg_upgrade --link`, which needs both versions of the binaries and is not covered by the script).
- Lucene indexes and files of the application are not touched by the migration.
- Kubernetes (Helm chart): the data are on a persistent volume. The same method applies: scale the database down, restore the dump into a new volume with the new version (for example in a one-off `Job`), then switch the claim of the chart. The procedure was not tested.

## Build image
For building the image you should use docker command:

```
docker build --no-cache -f Dockerfile -t ibpm/postgres:mercury-hgdb-3.0 .
```
where ``mercury-hgdb-3.0`` tag name is required by compositions (see composition definitions).

## Run image

Required environment variables:

| Name       | Description |
|------------|-------------|
| POSTGRES_PASSWORD | main password for PostgreSQL administrator user |
| HGDB_USER_PASSWORD | password technical user for IBPM Mercury (HgDB) system |
| PGDATA | database' data files directory |

Required volumes:

| Name       | Description |
|------------|-------------|
| /var/lib/postgresql/data |  database' files directory |

For running the container based on the image you can use docker command:

- Linux

```
docker run -d --name mercury-postgres-test \
 -p 15432:5432 \
 -e POSTGRES_PASSWORD=secret \
 -e HGDB_USER_PASSWORD=secret \
 -e PGDATA=/var/lib/postgresql/data/pgdata \
 -v postgres-db:/var/lib/postgresql/data \
 ibpm/postgres:mercury-hgdb-3.0
```

- Windows, PowerShell

```
docker run -d --name mercury-postgres-test `
 -p 15432:5432 `
 -e POSTGRES_PASSWORD=secret `
 -e HGDB_USER_PASSWORD=secret `
 -e PGDATA=/var/lib/postgresql/data/pgdata `
 -v postgres-db:/var/lib/postgresql/data `
 ibpm/postgres:mercury-hgdb-3.0

```
## Upgrade of an existing database (task 260)
A new installation gets the technical account `lu2hgdb` and the `SystemUser` rows from `docker-entrypoint-initdb.d`. An existing database needs them added by hand. Run `upgrade/260-ws-clients-realm-postgresql.sh` (psql variables `PGHOST`, `PGPORT`, `PGUSER`, `PGPASSWORD`; databases `LDAP_DB`, `DATA_DB`). The script is idempotent and does not overwrite anything. The table `com_ws_clients` is created by the server on start (`hibernate.hbm2ddl.auto=update`); the service clients (`admin`, `lu2hgdb-load`) are created on the first start by `mercury.ws.security.bootstrapClients`, and their tokens go to `ws-clients-bootstrap.txt`. For other databases use `mercury/db/common/01_ws_clients_<db>.sql` and the realm scripts in `mercury-gui-core/db`.
