# Iron - POI Excel Server for IBPM Mercury (HgDB)

Iron - POI Excel Server is a server of services supporting reading files in MS Excel format (*.xlsx).
You can read about that product on page [Iron - POI Excel Server](https://scisoftware.pl/docs/Products/Iron_POI_Server_Fe).

## About project

The image contains Iron - POI Excel Server **4.1.0.11**. It is built on the official Eclipse Temurin 17 JDK image on Red Hat UBI 9 minimal: [eclipse-temurin](https://hub.docker.com/_/eclipse-temurin) (`eclipse-temurin:17-jdk-ubi9-minimal`, with the DejaVu Sans font for report generation). The base image can be replaced with `--build-arg BASE_IMAGE=...`. The image is published for the `linux/amd64` platform.

The image defined in this project is a part of docker composes:
- [mercury-single-node](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-single-node) - compose of single node cluster of IBPM Mercury (HgDB).
- [mercury-two-node-cluster](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-two-node-cluster) - compose of two-nodes cluster of IBPM Mercury (HgDB).
- [mercury-three-node-cluster](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-three-node-cluster) - compose of three-nodes cluster of IBPM Mercury (HgDB).

The compose of IBPM Mercury (HgDB) cluster requires support for creating and reading files in MS Excel format (*.xlsx).
The functionality is used for import and export stored in the database data.
The image contains three predefined configurations to support a single, two and three node IBPM Mercury (HgDB) cluster, respectively. The appropriate configuration is selected on value of the basis of the ``HGDB_NODE`` environment variable assuming the values:
- node1 (default value) - node called "node1"
- node2 - node called "node2"
- node3 - node called "node3"

The server communicates with the [Apache ActiveMQ](https://hub.docker.com/r/scisoftware/activemq) broker (`tcp://activemq:61616`), so the host name of the broker must be `activemq`. IBPM Mercury (HgDB) reaches the server by RMI under the name given in the variable ``HOST_NAME`` (the name of the service in the compose, e.g. `poi-server-node1`).

On the first start with an empty data directory the container copies the sample reports (JasperReports templates) and sample files to it.

## Trial images

The images published on Docker Hub are **trial images**: they let you quickly set up a DEV environment. For a production installation (your own base image, another database, your own JDBC driver, your own passwords and settings) build your own images from the [mercury-docker](https://github.com/SciSoftwareSlawomirCichy/mercury-docker) project. The installation packages that the image is built from are not public; ask for access at `info@scisoftware.pl` (start the subject with the prefix `[HgDB 3.0]`).

## Image tags

The tag is `mercury-hgdb-3.0-<Iron POI Excel Server version>`, e.g. `scisoftware/poi-server:mercury-hgdb-3.0-4.1.0.11`.

## Ports and user

| Port | Description |
|------|-------------|
| 10090 | HTTPS of the server |
| 10099 | RMI (IBPM Mercury connects to it; do not publish it on the host) |

The process runs as the user `poiserver` (uid and gid 998). The directory mounted on `/opt/poi-server/data` must be writable for this user.

## Run compose
Launching the container is possible only within the compose together with:
- the [Apache ActiveMQ](https://hub.docker.com/r/scisoftware/activemq) container,
- the [PostgreSQL](https://hub.docker.com/r/scisoftware/postgres) container (the database of the broker).

Environment variables in composition:

| Name       | Container | Description |
|------------|-------------|-------------|
| POSTGRES_PASSWORD | postgres&#8209;db | main password for PostgreSQL administrator user |
| PGDATA | postgres&#8209;db | database' data files directory |
| HGDB_USER_PASSWORD | postgres&#8209;db activemq | password technical user for IBPM Mercury Enterprise system |
| HGDB_NODES | activemq | value of count IBPM Mercury (HgDB) cluster nodes, default value: 1 |
| POSTGRESQL_SERVER_NAME | activemq | server name of PostgreSQL database service  |
| MQ_ADMIN_PASSWORD | activemq | ActiveMQ 'admin' user password, default value: admin |
| MQ_USER_PASSWORD | activemq | ActiveMQ 'user' user password, default value: user  |
| HGDB_NODE | poi&#8209;server&#8209;node1 | Iron POI Excel Server node name, default value: node1 |
| HOST_NAME | poi&#8209;server&#8209;node1 | (optional) name under which the server is reachable for RMI clients (IBPM Mercury), default value: localhost; in a compose set it to the service name |

Required volumes:

| Name       | Container | Description |
|------------|-------------|-------------|
| /var/lib/postgresql/data | postgres&#8209;db | database' files directory |
| /opt/poi&#8209;server/data | poi&#8209;server&#8209;node1 | MS Excel files directory |

Sample docker compose definition file `docker-compose.yml`:

```yaml
networks:
  poi-server-network:
    driver: bridge

volumes:
  postgres-db:
    driver: local
    driver_opts:
      o: bind
      type: none
      device: /d/mercury/postgres-db
  poi-server:
    driver: local
    driver_opts:
      o: bind
      type: none
      device: /d/mercury/poi-server

services:

  poi-server-node1:
    image: scisoftware/poi-server:mercury-hgdb-3.0-4.1.0.11
    networks:
      - poi-server-network
    links:
      - postgres-db
      - activemq
    environment:
      - HGDB_NODE=node1
    depends_on:
      - activemq
    volumes:
      - poi-server:/opt/poi-server/data:rw
    ports:
      - "10090:10090"

  activemq:
    image: scisoftware/activemq:mercury-hgdb-3.0-5.19.12
    networks:
      - poi-server-network
    environment:
      - HGDB_NODES=1
      - POSTGRESQL_SERVER_NAME=postgres-db
      - HGDB_USER_PASSWORD=mercury01
      - MQ_ADMIN_PASSWORD=admin01
      - MQ_USER_PASSWORD=user01
    depends_on:
      - postgres-db
    ports:
      - "18161:8161"

  postgres-db:
    image: scisoftware/postgres:mercury-hgdb-3.0-17
    networks:
      - poi-server-network
    environment:
      - POSTGRES_PASSWORD=secret
      - PGDATA=/var/lib/postgresql/data/pgdata
      - HGDB_USER_PASSWORD=mercury01
    volumes:
      - postgres-db:/var/lib/postgresql/data:rw
    ports:
      - "15432:5432"
```

Change the `device` paths of the volumes to existing directories of your host (the directories must exist before the first start; the directory of the Excel files must be writable for the uid 998).

For running the compose based on the image you can use docker command:

```bash
docker compose up
```

For checking running service open in web browser address:
- https://localhost:10090/

The server uses a self-signed certificate, so the browser shows a warning.

## Source and documentation

The project sources, the compositions and the full documentation: [https://github.com/SciSoftwareSlawomirCichy/mercury-docker](https://github.com/SciSoftwareSlawomirCichy/mercury-docker).
