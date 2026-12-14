# IBPM Mercury (HgDB)

IBPM Mercury (HgDB) is a service server (SOAP and REST) ​​that allows you to manage any objects, also called cases. Its engine is based on the relational SQL model (data is stored in a relational database). The combination of objects and relationships allows you to use Mercury DB as an object database supporting ACID (Atomicity, Consistency, Isolation, Durability) transactions as well as integrating it with traditional BI (Business Intelligence) systems for business data analysis. It connects the world of NoSQL databases (such as ElasticSearch, Mongo DB) with the world of relational databases (Oracle, DB2, PostgreSQL, MySQL).

You can read about that product on page [https://hgdb.org/](https://hgdb-org.translate.goog/?_x_tr_sl=pl&_x_tr_tl=en&_x_tr_hl=pl&_x_tr_pto=wapp).

## About project

The image definition basing on the official image of AlmaLinux 9 on DockerHub: [AlmaLinux](https://hub.docker.com/_/almalinux) (compatible with RHEL 9, supported until 2032; it replaces the CentOS 8 image, which reached end of life). The base image can be replaced with `--build-arg BASE_IMAGE=...`.

The image defined in this project is a part of docker composes:
- [mercury-single-node](../mercury-single-node) - compose of single node cluster of IBPM Mercury (HgDB).
- [mercury-two-node-cluster](../mercury-two-node-cluster) - compose of two-nodes cluster of IBPM Mercury (HgDB).
- [mercury-three-node-cluster](../mercury-three-node-cluster) - compose of three-nodes cluster of IBPM Mercury (HgDB).

## Build image
For building the image you should use docker command:

```
docker build -f Dockerfile --no-cache -t ibpm/mercury:mercury-hgdb-3.0.4.90.2 .
```
where ``mercury-hgdb-3.0.4.90.2`` tag name is required by compositions (see composes definitions).

## Run compose
Launching the container is possible only within the compose together with:
- the [PostgreSQL](../postgresql/README.md) container.
- the [Apache ActiveMQ](../activemq/README.md) container.
- the [OpenLDAP](../openldap/README.md) container.
- the [Iron - POI Excel Serwer](../poi-server/README.md) container.
- the [Clustered Cache](../ehcache/README.md) container.

Environment variables in composition:

| Name       | Container | Description |
|------------|-------------|-------------|
| POSTGRES_PASSWORD | postgres&#8209;db | main password for PostgreSQL administrator user |
| PGDATA | postgres&#8209;db | database' data files directory |
| HGDB_USER_PASSWORD | postgres&#8209;db activemq | password technical user for IBPM Mercury (HgDB) system |
| HGDB_NODES | activemq ehcache&#8209;node1 | value of count IBPM Mercury (HgDB) cluster nodes, default value: 1 |
| POSTGRESQL_SERVER_NAME | activemq | server name of PostgreSQL database service  |
| MQ_ADMIN_PASSWORD | activemq | ActiveMQ 'admin' user password, default value: admin |
| MQ_USER_PASSWORD | activemq | ActiveMQ 'user' user password, default value: user  |
| LDAP_ORG_DC | openldap | acronym of organization name e.g. "scisoftware" |
| LDAP_OLC_SUFFIX | openldap | main root DN (Distinguished Name); in DN should be used value of LDAP_ORG_DC variable as DC attribute by pattern: dc=${LDAP_ORG_DC},dc=example,dc=com; e.g. "dc=scisoftware,dc=pl" |
| LDAP_ROOT_CN | openldap | admin user CN (Common Name) attribute e.g. "manager" |
| LDAP_ROOT_DN | openldap | admin user DN (Distinguished Name) attribute; in DN should be used values of LDAP_ROOT_CN variable as CN attribute and LDAP_OLC_SUFFIX by pattern: cn=${LDAP_ROOT_CN},${LDAP_OLC_SUFFIX}; e.g. "cn=manager,dc=scisoftware,dc=pl"|
| LDAP_ROOT_PASSWD | openldap | admin user password |
| LDAP_TECHNICAL_USER_CN | openldap | (optional) technical user name, with read privileges to all entries |
| LDAP_TECHNICAL_USER_PASSWD | openldap | (optional) technical user password, default value: "secret"|
| HGDB_NODE | poi&#8209;server&#8209;node1 ehcache&#8209;node1 mercury&#8209;node1 | node name |
| HOST_NAME | mercury&#8209;node1 | IBPM Mercury (HgDB) node host name  |
| HGDB_IS_CLUSTER | mercury&#8209;node1 | A flag with information whether the node is a member of a cluster. Values: true - yes, false - no |
| HGDB_ROLE | mercury&#8209;node1 | Role of node in cluster. Possible values: MASTER (main server, index Lucene manager) and SLAVE (index Lucene management is on MASTER order) |
| HGDB_HA_GROUP | mercury&#8209;node1 | high availability group name |
| HGDB_URL_SCHEMA | mercury&#8209;node1 | IBPM Mercury (HgDB) node URL schema. Possible values: "http" or "https" |
| HGDB_URL_HOST | mercury&#8209;node1 | IBPM Mercury (HgDB) node URL host name (with domain) e.g. "mercury-node1"  |
| HGDB_URL_PORT | mercury&#8209;node1 | IBPM Mercury (HgDB) node URL port number e.g. "8080"  |
| POI_SERVER_NAME | mercury&#8209;node1 | Iron - POI Excel Serwer host name - required for communication between IBPM Mercury (HgDB) and POI. Sample: "poi-server-node1" |
| LDAP_CONNECTION | mercury&#8209;node1 | LDAP Server connection URL - required for communication between IBPM Mercury (HgDB) and LDAP. Sample: "ldap://openldap:389" |
| LDAP_USERS_DN | mercury&#8209;node1 | Main LDAP tree with user entries e.g. "ou=People,dc=scisoftware,dc=pl" |
| LDAP_ROLES_DN | mercury&#8209;node1 | Main LDAP tree with group entries e.g. "ou=Groups,dc=scisoftware,dc=pl" |
| LDAP_CONNECTION_NAME | mercury&#8209;node1 | DN of technical user for connection definition  between IBPM Mercury (HgDB) and LDAP. Sample: "cn=FrontendAccount,ou=technical,dc=scisoftware,dc=pl" |
| LDAP_CONNECTION_PASSWD | mercury&#8209;node1 | Password of technical user for connection definition  between IBPM Mercury (HgDB) and LDAP. Sample: "secret" |
| POSTGRESQL_CONNECTION | mercury&#8209;node1 | PostgreSQL database connection definition. Value by pattern: <db_host_name>:<db_port>, e.g. "postgres-db:5432" |
| POSTGRESQL_PASSWD | mercury&#8209;node1 | password technical user for IBPM Mercury (HgDB) system |
| POSTGRESQL_POOL_MAX_TOTAL | 140 | `maxTotal` of the main JDBC pool (`jdbc/MercuryDB`, database `mercury-db`) per node |
| POSTGRESQL_POOL_COMMON_MAX_TOTAL | 40 | `maxTotal` of the JDBC pool of the common elements (`jdbc/MercuryDBCommon`) per node |
| POSTGRESQL_POOL_LDAP_MAX_TOTAL | 20 | `maxTotal` of the JDBC pool of the authentication (`jdbc/MercuryLdapDBPoSql`) per node. The sum of the pools of all nodes should not exceed `max_connections` of PostgreSQL (see the page "Database connection pools" in the documentation) |
| TOMCAT_CLUSTER_MEMBERS | (empty) | Host names of **all** nodes of the cluster separated by commas, including this node (e.g. "mercury&#8209;node1,mercury&#8209;node2,mercury&#8209;node3"); `HOST_NAME` must be on the list. Enables the Tomcat Cluster (replication of HTTP sessions), so that the login to GUI (FORM) works behind a load balancer with round-robin. Empty: disabled (a single node) |
| TOMCAT_CLUSTER_PORT | 4000 | Port of the replication of sessions between the nodes (do not publish it on the host) |
| ACTIVEMQ_TCP_CONNECTION | mercury&#8209;node1 | Apache ActiveMQ TCP connection definition. Value by pattern: <mq_host_name>:<mq_port>, e.g. "activemq:61616"|
| SECURITY_TOKEN | mercury&#8209;node1 | Cluster token (`mercury.ws.security.token`), required: a long random value, the same in every node (generate it with `bin/generate-security-token.sh`). It authenticates the nodes to each other (SOAP and `/remoting`); external clients get their own tokens |
| CMIS_OAUTH_CLIENT_ID | (empty) | OAuth client (from MRC_LDAP_OAUTH_CONFIG) whose realm verifies Basic authentication in CMIS. Empty: the default demo client GIUPortalClient from mercury.properties is used (Bearer token always works). Both values must be set together |
| CMIS_OAUTH_CLIENT_SECRET | (empty) | Secret of the OAuth client above. Do not store it in the repository |
| EHCACHE_TERRACOTA_CONNECTION | mercury&#8209;node1 | Ehcache connection definition e.g. "ehcache-node1:9410/clustered" |

Required volumes:

| Name       | Container | Description |
|------------|-------------|-------------|
| /var/lib/postgresql/data | postgres&#8209;db | database' files directory |
| /var/lib/ldap | openldap |  LDAP database' files directory |
| /etc/ldap/slapd.d | openldap |  LDAP database' configuration files directory |
| /opt/poi&#8209;server/data | poi&#8209;server-node1 | MS Excel files directory, volume should be shared with mercury&#8209;node1 container |
| /opt/mercury&#8209;3.0/poi&#8209;data | mercury&#8209;node1 | MS Excel files directory, volume should be shared with poi&#8209;server&#8209;node1 container |
| /opt/mercury&#8209;3.0/upload | mercury&#8209;node1 | Upload files directory |
| /opt/mercury&#8209;3.0/lucene | mercury&#8209;node1 | Lucene index files directory |

