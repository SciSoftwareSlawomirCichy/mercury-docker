# PostgreSQL

PostgreSQL is a powerful, open source object-relational database.
You can read about that product on page [https://www.postgresql.org/](https://www.postgresql.org/).

## About project

The image defined in this project is a element of composition for [IBPM Mercury Enterprise] (https://hgdb.org).
It is based on the official image of product available on DockerHub: [PostgreSQL] (https://hub.docker.com/_/postgres).

Why was this project created? The composition for IBPM Mercury Enterprise requires that the necessary databases to be initialized in the PostgreSQL engine. Thus, after starting the container, four databases will be created and loaded with predefined data:

- mercury-db - main database where are stored cases data.
- mercury-ldap - database for supporting authentication and authorization of users.
- mercury-common - database required for internal processes running in Mercury engine. 
- mercury-activemq - database supporting the queues in Apache ActiveMQ engine.

When initializing the database, the user ``mercury`` will be created with password defined in environment variable ``HGDB_USER_PASSWORD`` (default value ``mercury01``).

## Build image
For building the image you can use docker command:

## Run image
