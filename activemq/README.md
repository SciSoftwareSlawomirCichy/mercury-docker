# Apache ActiveMQ

Apache ActiveMQ® is the most popular open source, multi-protocol, Java-based message broker. It supports industry standard protocols so users get the benefits of client choices across a broad range of languages and platforms. Connect from clients written in JavaScript, C, C++, Python, .Net, and more. Integrate your multi-platform applications using the ubiquitous AMQP protocol. Exchange messages between your web applications using STOMP over websockets. Manage your IoT devices using MQTT. Support your existing JMS infrastructure and beyond. ActiveMQ offers the power and flexibility to support any messaging use-case.
You can read about that product on page [https://activemq.apache.org/](https://activemq.apache.org/).

## About project

The image definition basing on the official Eclipse Temurin 8 JDK image (Alpine) available on DockerHub: [eclipse-temurin](https://hub.docker.com/_/eclipse-temurin). The base image can be replaced with `--build-arg BASE_IMAGE=...`.

The image defined in this project is a part of docker composes:
- [mercury-single-node](../mercury-single-node) - compose of single node cluster of IBPM Mercury (HgDB).
- [mercury-two-node-cluster](../mercury-two-node-cluster) - compose of two-nodes cluster of IBPM Mercury (HgDB).
- [mercury-three-node-cluster](../mercury-three-node-cluster) - compose of three-nodes cluster of IBPM Mercury (HgDB).

The compose of IBPM Mercury (HgDB) cluster requires the necessary queue broker to support internal system processes. Thanks to defined queues, the system performs the tasks of asynchronous update of the Lucene index triggered after data update, as well as communication between individual cluster nodes, such as heart-bit informing about the life of a single node.

The image contains three predefined configurations to support a single, two and three node IBPM Mercury (HgDB) cluster, respectively. The appropriate configuration is selected on value of the basis of the ``HGDB_NODES`` environment variable assuming the values:
- 1 (default value) - one node called "node1"
- 2 - two nodes of cluster: "node1" and "node2"
- 3 - three nodes of cluster: "node1", "node2" and "node3"

## Build image
For building the image you should use docker command:

```bash
docker build -f Dockerfile -t ibpm/activemq:mercury-hgdb-3.0-5.19.12 .
```
where ``mercury-hgdb-3.0`` tag name is required by compositions (see composition definitions).

## Run compose
Launching the container is possible only within the compose together with the [PostgreSQL](../postgresql/README.md) container.

![Apache ActiveMQ Compose](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/blob/main/activemq/doc/activemq_compose.png?raw=true|width=840)

Required environment variables in composition:

| Name       | Container | Description |
|------------|-------------|-------------|
| POSTGRES_PASSWORD | postgres&#8209;db | main password for PostgreSQL administrator user |
| PGDATA | postgres&#8209;db | database' data files directory |
| HGDB_USER_PASSWORD | postgres&#8209;db activemq | password technical user for IBPM Mercury Enterprise system |
| HGDB_NODES | activemq | value of count IBPM Mercury (HgDB) cluster nodes, default value: 1 |
| POSTGRESQL_SERVER_NAME | activemq | server name of PostgreSQL database service  |
| MQ_ADMIN_PASSWORD | activemq | ActiveMQ 'admin' user password, default value: admin |
| MQ_USER_PASSWORD | activemq | ActiveMQ 'user' user password, default value: user  |

Required volumes:

| Name       | Container | Description |
|------------|-------------|-------------|
| /var/lib/postgresql/data | postgres&#8209;db | database' files directory |

Sample docker compose definition file [docker-compose.yml](./docker-compose.yml):

```yaml
networks:
  activemq-network:
    driver: bridge

volumes:
  postgres-db:
    driver: local
    driver_opts:
      o: bind
      type: none
      device: /d/mercury/postgres-db
 
services:

  activemq:
    image: ${HGDB_REGISTRY:-}scisoftware/activemq:mercury-hgdb-3.0-5.19.12
    networks:
      - activemq-network
    links:
      - postgres-db      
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
    image: ${HGDB_REGISTRY:-}scisoftware/postgres:mercury-hgdb-3.0-17
    networks:
      - activemq-network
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
- http://localhost:18161/admin/index.jsp

![Apache ActiveMQ Page](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/blob/main/activemq/doc/activemq_page.png?raw=true|width=840)
