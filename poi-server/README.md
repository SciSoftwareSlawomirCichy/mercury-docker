# Iron - POI Excel Serwer

Iron - POI Excel Server is a server of services supporting reading files in MS Excel format (*.xlsx).
You can read about that product on page [Iron - POI Excel Server](https://scisoftware.pl/docs/Products/Iron_POI_Server_Fe).

## About project

The image definition basing on the official Eclipse Temurin 17 JDK image (Red Hat UBI 9 minimal) available on DockerHub: [eclipse-temurin](https://hub.docker.com/_/eclipse-temurin). The base image can be replaced with `--build-arg BASE_IMAGE=...`.

The image defined in this project is a part of docker composes:
- [mercury-single-node](../mercury-single-node) - compose of single node cluster of IBPM Mercury (HgDB).
- [mercury-two-node-cluster](../mercury-two-node-cluster) - compose of two-nodes cluster of IBPM Mercury (HgDB).
- [mercury-three-node-cluster](../mercury-three-node-cluster) - compose of three-nodes cluster of IBPM Mercury (HgDB).

The compose of IBPM Mercury (HgDB) cluster requires support for creating and reading files in MS Excel format (*.xlsx).
The functionality is used for import and export stored in the database data. 
The image contains three predefined configurations to support a single, two and three node IBPM Mercury (HgDB) cluster, respectively. The appropriate configuration is selected on value of the basis of the ``HGDB_NODE`` environment variable assuming the values:
- node1 (default value) - node called "node1"
- node2 - node called "node2"
- node3 - node called "node3"

## Build image
For building the image you should use docker command:

```bash
export HGDB_REGISTRY=nexus.scisoftware.local:5000/
export HGDB_POI_SERVER_VERSION=4.1.0.11
docker build -f Dockerfile\
 --build-arg POI_SERVER_VERSION=${HGDB_POI_SERVER_VERSION}\
 --no-cache\
 -t ${HGDB_REGISTRY}scisoftware/poi-server:mercury-hgdb-3.0-${HGDB_POI_SERVER_VERSION} .
```
where ``mercury-hgdb-3.0`` tag name is required by compositions (see composition definitions).

## Run compose
Launching the container is possible only within the compose together with:
- the [PostgreSQL](../postgresql/README.md) container.
- the [Apache ActiveMQ](../activemq/README.md) container.

![Iron POI Excel Server Compose](./doc/poi-server-compose.png?raw=true|width=840)

Required environment variables in composition:

| Name       | Container | Description |
|------------|-------------|-------------|
| POSTGRES_PASSWORD | postgres&#8209;db | main password for PostgreSQL administrator user |
| PGDATA | postgres&#8209;db | database' data files directory |
| HGDB_USER_PASSWORD | postgres-db activemq | password technical user for IBPM Mercury Enterprise system |
| HGDB_NODES | activemq | value of count IBPM Mercury (HgDB) cluster nodes, default value: 1 |
| POSTGRESQL_SERVER_NAME | activemq | server name of PostgreSQL database service  |
| MQ_ADMIN_PASSWORD | activemq | ActiveMQ 'admin' user password, default value: admin |
| MQ_USER_PASSWORD | activemq | ActiveMQ 'user' user password, default value: user  |
| HGDB_NODE | poi&#8209;server&#8209;node1 | Iron POI Excel Server node name |

Required volumes:

| Name       | Container | Description |
|------------|-------------|-------------|
| /var/lib/postgresql/data | postgres&#8209;db | database' files directory |
| /opt/poi&#8209;server/data | poi&#8209;server&#8209;node1 | MS Excel files directory |

Sample docker compose definition file [docker-compose.yml](./docker-compose.yml):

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

For running the compose based on the image you can use docker command:

```bash
docker compose up
```

For checking running service open in web browser address: 
- https://localhost:10090/

![Iron POI Excel Server Page](./doc/poi-server-page.png?raw=true|width=840)
