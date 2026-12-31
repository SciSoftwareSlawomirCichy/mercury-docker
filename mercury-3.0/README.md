# IBPM Mercury (HgDB)

IBPM Mercury (HgDB) is a service server (SOAP and REST) ​​that allows you to manage any objects, also called cases. Its engine is based on the relational SQL model (data is stored in a relational database). The combination of objects and relationships allows you to use Mercury DB as an object database supporting ACID (Atomicity, Consistency, Isolation, Durability) transactions as well as integrating it with traditional BI (Business Intelligence) systems for business data analysis. It connects the world of NoSQL databases (such as ElasticSearch, Mongo DB) with the world of relational databases (Oracle, DB2, PostgreSQL, MySQL).

You can read about that product on page [https://hgdb.org/](https://hgdb-org.translate.goog/?_x_tr_sl=pl&_x_tr_tl=en&_x_tr_hl=pl&_x_tr_pto=wapp).

## About project

The image definition basing on the official image of AlmaLinux 9 on DockerHub: [AlmaLinux](https://hub.docker.com/_/almalinux) (compatible with RHEL 9, supported until 2032; it replaces the CentOS 8 image, which reached end of life). The base image can be replaced with `--build-arg BASE_IMAGE=...`.

The image defined in this project is a part of docker composes:
- [mercury-single-node](../mercury-single-node) - compose of single node cluster of IBPM Mercury (HgDB).
- [mercury-two-node-cluster](../mercury-two-node-cluster) - compose of two-nodes cluster of IBPM Mercury (HgDB).
- [mercury-three-node-cluster](../mercury-three-node-cluster) - compose of three-nodes cluster of IBPM Mercury (HgDB).

## Public images and your own image

The images published on Docker Hub (`scisoftware/mercury` and the others) are **trial images**: they let you start a DEV environment on PostgreSQL quickly. For any other use (another database, your own JDBC driver, your own base image, a production installation) build your own image from this project. The installation packages the image is built from are **not public**.

### What you need

1. **Access to the packages.** The repository `mercury-docker-packages` on [https://nexusrepo.scisoftware.pl/](https://nexusrepo.scisoftware.pl/). Ask for access at `info@scisoftware.pl`; start the subject with the prefix `[HgDB 3.0]`. The repository has the installation packages for **PostgreSQL, Oracle, MySQL and Microsoft SQL Server**; these are the databases supported officially. The server libraries are also available as Maven artifacts from the same server, e.g. `io.hgdb.mercury:mercury-entities:ORACLE-3.0.5.1` (for developers; the installation package already contains the entities of its database).
2. **Three files for this image**, with the names set by the variables of the [Dockerfile](Dockerfile): the installation package (`HGDB_VERSION`, e.g. `mercury-install-package-3.0.5.1.POSTGRESQL.20261217.zip`), Apache Tomcat (`TOMCAT_VERSION`) and the JDK (`JAVA_PACKAGE`, Java 17). Take the exact name of the package of your database from the listing of the repository.
3. **The JDBC driver of your database** (see below). The installation packages carry only the PostgreSQL driver.

### Step 1 - make the packages reachable for the build

The Dockerfile downloads the three files with `curl` **without logging in** (`--build-arg PACKAGES_URL=<address>`), so the private repository cannot be used directly. Put the downloaded files under any address that the build can read without credentials, for example:

- a repository of your own (a Nexus `raw` repository or a web server inside your network) with the files in its root, or
- a temporary web server on the machine that builds the image, started in the directory with the three files (for example `python -m http.server 8000`), and `PACKAGES_URL=http://host.docker.internal:8000`. The server must listen on an address reachable from the build container (not only on `127.0.0.1`); stop it after the build, because it serves the packages to everybody who can reach the port.

### Step 2 - build the image for PostgreSQL

```bash
docker build -f Dockerfile --no-cache \
  --build-arg PACKAGES_URL=<address of the files> \
  -t <your namespace>/mercury:mercury-hgdb-3.0.5.1 .
```

The tag is the one the compositions expect (`mercury-hgdb-<version>`); the compositions take the prefix from the variable `HGDB_REGISTRY` (e.g. `HGDB_REGISTRY=registry.example.com/`), or you change `image:` in `docker-compose.yml`. The version of the package comes from the line `ENV HGDB_VERSION` of the Dockerfile.

### Step 3 - build the image for another database

The image is prepared for PostgreSQL. The files below contain the database-dependent elements; change them **before** the build (they are in the directory [docker-init-config](docker-init-config), which the Dockerfile copies into the image). The names of the environment variables `POSTGRESQL_*` stay as they are: they only carry the address, the user and the password of the database, whatever its type.

| # | File | What to change |
|---|------|----------------|
| 1 | `Dockerfile` | `ENV HGDB_VERSION`: the package of your database (`3.0.5.1.<DATABASE>.<date>`, `<DATABASE>` = `ORACLE`, `MYSQL` or `MSSQL`, as in the name of the downloaded file). Lines `rm -f ...postgresql-*.jar` and `cp ...postgresql-42.7.14.jar`: the image removes the PostgreSQL drivers and copies its own driver into `lib` and `jdbcdrivers`. Put the driver of your database in `docker-init-config/jdbcdrivers/` and copy it in the same way (the server and `mercury-cmd` read `jdbcdrivers`). |
| 2 | `docker-init-config/apache-tomcat/conf/context.xml.docker-init` | Three data sources `jdbc/MercuryDB`, `jdbc/MercuryDBCommon` and `jdbc/MercuryLdapDBPoSql`: the attributes `driverClassName` and `url`. Keep the words `POSTGRESQL_CONNECTION`, `POSTGRESQL_USER` and `POSTGRESQL_PASSWD`: `bin/mercury-server.sh` replaces them at the start of the container (`POSTGRESQL_CONNECTION` is replaced in the whole `url`, so put it where the host and the port are). Examples of the form (check the documentation of your driver): `oracle.jdbc.OracleDriver` and `jdbc:oracle:thin:@//POSTGRESQL_CONNECTION/<service>`; `com.mysql.cj.jdbc.Driver` and `jdbc:mysql://POSTGRESQL_CONNECTION/<database>`; `com.microsoft.sqlserver.jdbc.SQLServerDriver` and `jdbc:sqlserver://POSTGRESQL_CONNECTION;databaseName=<database>` (in XML write `&amp;` for `&`). The template uses **one user and one password for all three** data sources; if your databases are separate schemas with separate users, extend the template (and the script, see 7). |
| 3 | `docker-init-config/config/commandLine.properties` | The same for the tool `mercury-cmd` (generation of the Lucene index, tools in the container): `mercury.cmd.db.default.url` and `mercury.cmd.db.common.url` (the words `POSTGRESQL_*` are replaced as in 2). |
| 4 | `docker-init-config/classes/mercuryWebContextSpring.xml` | The line `classpath:mercury-ws-app/database-postgresql.properties` selects the file with the Hibernate settings. Select the file of your database (`database-oracle.properties`, `database-mysql.properties`, `database-mssql.properties`; the alternatives are in the commented lines). |
| 5 | `docker-init-config/config/mercury.properties` | `mercury.database.dialect=postgresql`: set `oracle`, `mysql` or `mssql`. The value selects the persistence layer (`dao-<value>.xml` in the server), so it must be one of these words. |
| 6 | `docker-init-config/classes/mercury-ws-app/database-<db>.properties` | Check `hibernate.dialect` for the version of your database. **Caution, MSSQL:** the file `database-mssql.properties` in the image has `hibernate.hbm2ddl.auto=create` (the files for PostgreSQL, Oracle and MySQL have `update`), which makes Hibernate create the schema again at the start. Set `update` before the first start with data. |
| 7 | `docker-init-config/bin/mercury-server.sh` | Needs no change when you keep the words `POSTGRESQL_*` in the templates 2 and 3. Change it only if you add variables (for example a separate user per data source) or another form of the connection string. |

What the container does **not** do for another database:

- **It does not create the databases.** The PostgreSQL image creates `mercury-db`, `mercury-common`, `mercury-ldap` and `mercury-activemq` with the scripts of `../postgresql/docker-entrypoint-initdb.d`. For another database prepare the schemas, the users and the grants yourself.
- **Authentication tables.** The tables of the authentication and the initial data (OAuth clients, the mapping of the roles) come in the PostgreSQL image from `postgresql/docker-entrypoint-initdb.d/02-init-ldap-tables.sql`. The installation package does not contain SQL scripts. In the sources of the server there are scripts for other databases: `MRC_LDAP_CREATE_SCHEMA_oracle.sql` and `MRC_LDAP_CREATE_SCHEMA_mysql.sql` (module `mercury-gui-core`, directory `db`; **there is no such script for MSSQL**), and the scripts of the common elements `db/common/01_ws_clients_<db>.sql` and `02_system_settings_<db>.sql` for Oracle, MySQL and MSSQL. Ask for them at `info@scisoftware.pl` (the subject with the prefix `[HgDB 3.0]`). The initial data have to be taken over from the PostgreSQL script.
- **Apache ActiveMQ keeps its messages in PostgreSQL** (the database `mercury-activemq`, the image carries the PostgreSQL driver). The compositions therefore still need the PostgreSQL container, even when the data of Mercury are in another database. If you want ActiveMQ on another database, change its persistence adapter in `../activemq/conf/*_activemq.xml` and add the driver to the ActiveMQ image.
- **The compositions** (`../mercury-single-node` and the others) and the Helm charts use the PostgreSQL container for the database of Mercury. Remove it from the composition only after the steps above.

> **Status of the instruction.** The image for PostgreSQL is built and tested by the maintainers (smoke tests of the compositions of one, two and three nodes). The steps for Oracle, MySQL and Microsoft SQL Server come from the analysis of the configuration files and of the sources and were **not run end-to-end**; the packages of these databases and the databases themselves were not available when the instruction was written. If a step does not work for your database, write to `info@scisoftware.pl` (the subject with the prefix `[HgDB 3.0]`).

## Build image
For building the image of the release 3.0.5.1 on PostgreSQL you should use docker command (see "Public images and your own image" for the files and the address of the packages):

```
docker build -f Dockerfile --no-cache --build-arg PACKAGES_URL=<address of the files> -t scisoftware/mercury:mercury-hgdb-3.0.5.1 .
```
where ``mercury-hgdb-3.0.5.1`` tag name is required by compositions (see composes definitions).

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
| HGDB_POI_SERVER_VERSION | 4.1.0.11 | Iron - POI Excel Serwer version (`excel.server.version` in `mercury.properties`) |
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

