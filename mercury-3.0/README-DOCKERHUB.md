# IBPM Mercury (HgDB)

IBPM Mercury (HgDB) is a service server (SOAP and REST) that allows you to manage any objects, also called cases. Its engine is based on the relational SQL model (data is stored in a relational database). The combination of objects and relationships allows you to use Mercury DB as an object database supporting ACID (Atomicity, Consistency, Isolation, Durability) transactions as well as integrating it with traditional BI (Business Intelligence) systems for business data analysis. It connects the world of NoSQL databases (such as ElasticSearch, Mongo DB) with the world of relational databases (Oracle, DB2, PostgreSQL, MySQL).

You can read about that product on page [https://hgdb.org/](https://hgdb.org/).

## About project

The image contains IBPM Mercury (HgDB) server **3.0.5.1** (the package for PostgreSQL) running on Apache Tomcat **9.0.123** and Eclipse Temurin **17** (OpenJDK 17.0.21.1+2). It is built on the official AlmaLinux 9 image available on DockerHub: [AlmaLinux](https://hub.docker.com/_/almalinux) (compatible with RHEL 9). The base image can be replaced with `--build-arg BASE_IMAGE=...`. The image is published for the `linux/amd64` platform. The process runs as the user `mercury` (uid and gid 1000).

The image defined in this project is a part of docker composes:
- [mercury-single-node](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-single-node) - compose of single node cluster of IBPM Mercury (HgDB).
- [mercury-two-node-cluster](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-two-node-cluster) - compose of two-nodes cluster of IBPM Mercury (HgDB).
- [mercury-three-node-cluster](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-three-node-cluster) - compose of three-nodes cluster of IBPM Mercury (HgDB).

## Trial images

The images published on Docker Hub are **trial images**: they let you quickly set up a DEV environment. For a production installation (your own base image, another database, your own JDBC driver, your own passwords and settings) build your own images from the [mercury-docker](https://github.com/SciSoftwareSlawomirCichy/mercury-docker) project. The installation packages that the image is built from are not public; ask for access at `info@scisoftware.pl` (start the subject with the prefix `[HgDB 3.0]`). The steps, including a build for Oracle, MySQL and Microsoft SQL Server, are described in the section "Public images and your own image" of [mercury-3.0/README.md](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-3.0).

## Image tags

The tag is `mercury-hgdb-<server version>`, e.g. `scisoftware/mercury:mercury-hgdb-3.0.5.1`.

## Ports

| Port | Description |
|------|-------------|
| 8080 | HTTP of the node (Tomcat); in a composition it is reached through the load balancer [scisoftware/mercury-lb](https://hub.docker.com/r/scisoftware/mercury-lb) |
| 4000 | replication of HTTP sessions between the nodes (Tomcat Cluster; do not publish it on the host) |
| 1099 | RMI |

## Run compose
Launching the container is possible only within the compose together with:
- the [PostgreSQL](https://hub.docker.com/r/scisoftware/postgres) container,
- the [Apache ActiveMQ](https://hub.docker.com/r/scisoftware/activemq) container,
- the [OpenLDAP](https://hub.docker.com/r/scisoftware/openldap) container,
- the [Iron - POI Excel Server](https://hub.docker.com/r/scisoftware/poi-server) container,
- the [Clustered Cache](https://hub.docker.com/r/scisoftware/ehcache) container,
- the [Load Balancer](https://hub.docker.com/r/scisoftware/mercury-lb) container (reverse proxy with HTTPS in front of the nodes).

The easiest way to start is the ready composition from the [GitHub project](https://github.com/SciSoftwareSlawomirCichy/mercury-docker): download the directory `mercury-single-node`, adjust the paths of the volumes (`device:`) in `docker-compose.yml` to existing directories of your host, set the passwords and the cluster token in `mercury-hgdb.env` and start it:

```bash
docker compose --env-file mercury-hgdb.env up
```

`SECURITY_TOKEN` in `mercury-hgdb.env` is required: a long random value (generate it with `bin/generate-security-token.sh` of the project). Without it the container does not start. Change all default passwords in a production environment.

On the first start with an empty database the server creates the service clients `admin` and `lu2hgdb-load` and writes their tokens **once** to the file `/opt/mercury-3.0/config/ws-clients-bootstrap.txt` of the `MASTER` node. Read it and delete it (see the description of the composition).

Environment variables of the container `mercury-node1` (the main ones; the full list is in the description of the compositions):

| Name       | Description |
|------------|-------------|
| HGDB_NODE | node name: node1, node2 or node3 |
| HOST_NAME | IBPM Mercury (HgDB) node host name, e.g. "mercury-node1" |
| HGDB_IS_CLUSTER | whether the node is a member of a cluster. Values: true, false |
| HGDB_ROLE | role of the node in the cluster: MASTER (main server, Lucene index manager) or SLAVE |
| HGDB_HA_GROUP | high availability group name |
| HGDB_URL_SCHEMA | node URL schema: "http" or "https" |
| HGDB_URL_HOST | node URL host name (with domain) |
| HGDB_URL_PORT | node URL port number |
| POI_SERVER_NAME | Iron - POI Excel Server host name, e.g. "poi-server-node1" |
| HGDB_POI_SERVER_VERSION | Iron - POI Excel Server version (`excel.server.version`), e.g. "4.1.0.11" |
| LDAP_CONNECTION | LDAP Server connection URL, e.g. "ldap://openldap:389" |
| LDAP_USERS_DN | main LDAP tree with user entries, e.g. "ou=People,dc=scisoftware,dc=pl" |
| LDAP_ROLES_DN | main LDAP tree with group entries, e.g. "ou=Groups,dc=scisoftware,dc=pl" |
| LDAP_CONNECTION_NAME | DN of the technical LDAP user, e.g. "cn=FrontendAccount,ou=technical,dc=scisoftware,dc=pl" |
| LDAP_CONNECTION_PASSWD | password of the technical LDAP user |
| POSTGRESQL_CONNECTION | PostgreSQL connection by pattern `<db_host_name>:<db_port>`, e.g. "postgres-db:5432" |
| POSTGRESQL_USER | database user, default value: mercury |
| POSTGRESQL_PASSWD | password of the database user (the same as `HGDB_USER_PASSWORD` of the PostgreSQL container) |
| POSTGRESQL_POOL_MAX_TOTAL | `maxTotal` of the main JDBC pool per node, default value: 140 |
| POSTGRESQL_POOL_COMMON_MAX_TOTAL | `maxTotal` of the JDBC pool of the common elements per node, default value: 40 |
| POSTGRESQL_POOL_LDAP_MAX_TOTAL | `maxTotal` of the JDBC pool of the authentication per node, default value: 20. The sum of the pools of all nodes must not exceed `max_connections` of PostgreSQL |
| ACTIVEMQ_TCP_CONNECTION | Apache ActiveMQ TCP connection, e.g. "activemq:61616" |
| EHCACHE_TERRACOTA_CONNECTION | Clustered Cache connection, e.g. "ehcache-node1:9410/clustered" |
| SECURITY_TOKEN | cluster token, **required**: a long random value, the same in every node. It authenticates the nodes to each other; external clients get their own tokens |
| TOMCAT_CLUSTER_MEMBERS | host names of all nodes of the cluster separated by commas (including this node); enables the replication of HTTP sessions behind a load balancer. Empty: disabled |
| CMIS_OAUTH_CLIENT_ID, CMIS_OAUTH_CLIENT_SECRET | (optional) OAuth client whose realm verifies Basic authentication in CMIS; both values must be set together |

Required volumes:

| Name       | Description |
|------------|-------------|
| /opt/mercury&#8209;3.0/lucene | Lucene index files directory |
| /opt/mercury&#8209;3.0/upload | upload files directory |
| /opt/mercury&#8209;3.0/poi&#8209;data | MS Excel files directory, shared with the Iron - POI Excel Server container (`/opt/poi-server/data`) |

## Source and documentation

The project sources, the compositions and the full documentation: [https://github.com/SciSoftwareSlawomirCichy/mercury-docker](https://github.com/SciSoftwareSlawomirCichy/mercury-docker).
