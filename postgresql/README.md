# PostgreSQL

PostgreSQL is a powerful, open source object-relational database.
You can read about that product on page [https://www.postgresql.org/](https://www.postgresql.org/).

## About project

The image definition basing on the official image of product available on DockerHub: [PostgreSQL](https://hub.docker.com/_/postgres).

The image defined in this project is a element of compositions:
- [mercury-single-node](../mercury-single-node/README.md)) - composition of single node cluster of IBPM Mercury Enterprise.
- [mercury-three-node-cluster](../mercury-single-node/README.md)) - composition of two-nodes cluster of IBPM Mercury Enterprise.
- [mercury-two-node-cluster](../mercury-single-node/README.md)) - composition of three-nodes cluster of IBPM Mercury Enterprise.

Why was this project created? The composition for IBPM Mercury Enterprise cluster requires that the necessary databases to be initialized in the PostgreSQL engine. Thus, after starting the container, four databases will be created and loaded with predefined data:

- mercury-db - main database where are stored cases data.
- mercury-ldap - database for supporting authentication and authorization of users.
- mercury-common - database required for internal processes running in Mercury engine. 
- mercury-activemq - database supporting the queues in Apache ActiveMQ engine.

When initializing the database, the user ``mercury`` will be created with password defined in environment variable ``HGDB_USER_PASSWORD`` (default value ``mercury01``).

## Build image
For building the image you can use docker command:

```
docker build --no-cache -f Dockerfile -t ibpm/postgres:mercury-hgdb-3.0 .
```
where ``mercury-hgdb-3.0`` is required tag name for composition for [IBPM Mercury Enterprise](https://hgdb.org).

## Run image

Required environment variables:

| Name       | Description |
|------------|-------------|
| POSTGRES_PASSWORD | main password for PostgreSQL administrator user |
| HGDB_USER_PASSWORD | password technical user for IBPM Mercury Enterprise system |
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