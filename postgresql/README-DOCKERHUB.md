# PostgreSQL for IBPM Mercury (HgDB)

PostgreSQL is a powerful, open source object-relational database.
You can read about that product on page [https://www.postgresql.org/](https://www.postgresql.org/).

## About project

The image is built on the official PostgreSQL image available on DockerHub: [PostgreSQL](https://hub.docker.com/_/postgres), in version **17.11** (`ARG POSTGRES_VERSION`). It adds the scripts that initialize the databases of IBPM Mercury (HgDB). The image is published for the `linux/amd64` platform.

The image defined in this project is a part of docker composes:
- [mercury-single-node](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-single-node) - compose of single node cluster of IBPM Mercury (HgDB).
- [mercury-two-node-cluster](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-two-node-cluster) - compose of two-nodes cluster of IBPM Mercury (HgDB).
- [mercury-three-node-cluster](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-three-node-cluster) - compose of three-nodes cluster of IBPM Mercury (HgDB).

The compose of IBPM Mercury (HgDB) cluster requires that the necessary databases to be initialized in the PostgreSQL engine. Thus, after the first start of the container (with an empty data directory), four databases will be created and loaded with predefined data:

- mercury-db - main database where are stored cases data.
- mercury-ldap - database for supporting authentication and authorization of users.
- mercury-common - database required for internal processes running in Mercury engine.
- mercury-activemq - database supporting the queues in Apache ActiveMQ engine.

When initializing the database, the user ``mercury`` will be created with password defined in environment variable ``HGDB_USER_PASSWORD`` (default value ``mercury01``).

## Trial images

The images published on Docker Hub are **trial images**: they let you quickly set up a DEV environment. For a production installation (your own base image, another database, your own JDBC driver, your own passwords and settings) build your own images from the [mercury-docker](https://github.com/SciSoftwareSlawomirCichy/mercury-docker) project.

## Image tags

The tag is `mercury-hgdb-3.0-<PostgreSQL major version>`, e.g. `scisoftware/postgres:mercury-hgdb-3.0-17`.

## Upgrading from PostgreSQL 14

**The data directory of PostgreSQL is not compatible between major versions.** The image started on a data directory created by PostgreSQL 14 (the base of the images published earlier) does not start (`database files are incompatible with server`). Migrate the data before the first start of the composition on the new image (dump and restore); the script `bin/postgres-migrate.sh` and the procedure are in the [GitHub project](https://github.com/SciSoftwareSlawomirCichy/mercury-docker). Back up the data directory first.

## Build image
For building the image you should use docker command:

```bash
docker build --no-cache -f Dockerfile -t scisoftware/postgres:mercury-hgdb-3.0-17 .
```

To build the image on another PostgreSQL 17 release use the build argument `--build-arg POSTGRES_VERSION=<version>`.

## Run image

Environment variables:

| Name       | Description |
|------------|-------------|
| POSTGRES_PASSWORD | main password for PostgreSQL administrator user |
| HGDB_USER_PASSWORD | password technical user for IBPM Mercury (HgDB) system, default value: mercury01 |
| PGDATA | database' data files directory |

Change all default passwords in a production environment.

Required volumes:

| Name       | Description |
|------------|-------------|
| /var/lib/postgresql/data |  database' files directory |

For running the container based on the image you can use docker command:

- Linux

```bash
docker run -d --name mercury-postgres-test \
 -p 15432:5432 \
 -e POSTGRES_PASSWORD=secret \
 -e HGDB_USER_PASSWORD=secret \
 -e PGDATA=/var/lib/postgresql/data/pgdata \
 -v postgres-db:/var/lib/postgresql/data \
 scisoftware/postgres:mercury-hgdb-3.0-17
```

- Windows, PowerShell

```powershell
docker run -d --name mercury-postgres-test `
 -p 15432:5432 `
 -e POSTGRES_PASSWORD=secret `
 -e HGDB_USER_PASSWORD=secret `
 -e PGDATA=/var/lib/postgresql/data/pgdata `
 -v postgres-db:/var/lib/postgresql/data `
 scisoftware/postgres:mercury-hgdb-3.0-17
```

The default limit of 100 connections of PostgreSQL is too low for the connection pools of IBPM Mercury (HgDB): the compositions start the server with `-c max_connections=250` (one node) and more for clusters (see the compositions).

## Source and documentation

The project sources, the compositions and the full documentation: [https://github.com/SciSoftwareSlawomirCichy/mercury-docker](https://github.com/SciSoftwareSlawomirCichy/mercury-docker).
