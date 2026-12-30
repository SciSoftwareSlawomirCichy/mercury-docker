# IBPM Mercury (HgDB) Load Balancer

Image of container with preconfigured Nginx. Nginx is a web server that can also be used as a reverse proxy, load balancer, mail proxy and HTTP cache, so is used as a proxy and load balancer to access the IBPM Mercury (HgDB) cluster nodes. You can read about that product on page [https://www.nginx.com/](https://www.nginx.com/).

## About project

The image definition basing on the official image of AlmaLinux 9 on DockerHub: [AlmaLinux](https://hub.docker.com/_/almalinux) (compatible with RHEL 9, supported until 2032; it replaces the CentOS 8 image, which reached end of life). The base image can be replaced with `--build-arg BASE_IMAGE=...`.

The image defined in this project is a part of docker composes:
- [mercury-single-node](../mercury-single-node) - compose of single node cluster of IBPM Mercury (HgDB).
- [mercury-two-node-cluster](../mercury-two-node-cluster) - compose of two-nodes cluster of IBPM Mercury (HgDB).
- [mercury-three-node-cluster](../mercury-three-node-cluster) - compose of three-nodes cluster of IBPM Mercury (HgDB).

## Pinning a request to one node (`n=<node>`)

By default Nginx balances the traffic (round robin) between all nodes, so successive requests of one browser reach different nodes. That is
fine for the services, but not for the pages that describe **one node**: the administration pages (logger levels, index secretaries, Lucene
queries monitor) show the state of the node that answered, and a change of a logger level applies to that node only.

Every configuration (`1_mercury.conf`, `2_mercury.conf`, `3_mercury.conf`) therefore defines, besides the group `cluster_hgdb`, one upstream
per node (`cluster_hgdb_node1`, ...) and routes the request by the parameter `n`:

| Request | Effect |
| :--- | :--- |
| `https://<host>:1443/mercury-ws-app/?n=node2` | the request goes to `node2` and the cookie `hgdb_node=node2` is set (`Secure`, `HttpOnly`, `SameSite=Lax`), so all following requests of the browser (pages, AJAX calls of the pages, REST) go to `node2` too |
| `...?n=node3` | switches to another node (the parameter has priority over the cookie) |
| `...?n=auto` (or `n=all`) | deletes the cookie and goes back to the load balancing |
| no parameter | the cookie decides; without the cookie the traffic is balanced |

Only the node names of the given configuration are accepted (`node1` in the single-node, `node1`-`node2` in the two-node and `node1`-`node3`
in the three-node configuration). Any other value of the parameter or of the cookie is ignored (the traffic is balanced). The node pinned for a
browser is not a security feature: every client can choose a node.

### Nodes in maintenance (index restore)

While a node restores its Lucene index from a backup (`mercury-cmd index-restore`), its index is out of date, so the node answers client
requests with `503 Service Unavailable` and the header `Retry-After` (the servlet filter `NodeMaintenanceFilter` of `mercury-ws-app`; the
administration paths `/rest/token`, `/rest/service/LuceneIndexBackupExtRest` and the traffic between nodes `/remoting/`, `/monitor/` still
work). The load balancer reacts to it in every configuration:

- the servers of the group `cluster_hgdb` have `max_fails=1 fail_timeout=30s`, so the first `503` marks the node as unavailable for 30 seconds
  and the following requests go to the other nodes;
- `proxy_next_upstream http_503 non_idempotent` repeats the request on the next node after a `503`, also a `POST`: the node rejects the
  request before it starts to process it, so the repetition is safe. `error` and `timeout` are intentionally **not** listed: together with
  `non_idempotent` they would repeat a `POST` that failed or timed out while it was processed and could execute an operation twice. The
  consequence: a request that reaches a node that has just stopped (connection refused) is not repeated (the client gets `502`), but the node is
  skipped from then on.

A client pinned to one node (`?n=node2`) has a single server in the group, so it gets the `503` directly.

### Upgrading an existing installation

The container creates its configuration (`conf.d/mercury.conf`, certificates) **only when the `nginx-conf` volume is empty** (the log says
`Alredy configured...` otherwise). A new image on an existing volume (Docker volume, or the persistent volume claim
`mercurysinglenode-nginx-conf` of the Helm chart) therefore keeps the old configuration, and the `n=<node>` parameter does not work. Choose one:

- empty the `nginx-conf` volume and restart the container (the configuration and the self-signed certificates are generated again), or
- replace the file by hand: copy `docker-init-config/conf/<N>_mercury.conf` (N = the number of nodes) to `conf.d/mercury.conf` of the volume,
  replace the words `SERVER_NAME`, `DOMAIN_NAME` and `HTTPS_PORT` by the values of the installation and restart the container.

## Build image
For building the image you should use docker command:

```bash
docker build -f Dockerfile -t ibpm/mercury-lb:mercury-hgdb-3.0-<version> .
```
where ``mercury-hgdb-3.0-<version>`` tag name is required by compositions (see composes definitions).

## Run compose
Launching the container is possible only within the compose together with:
- the [PostgreSQL](../postgresql) container.
- the [Apache ActiveMQ](../activemq) container.
- the [OpenLDAP](../openldap) container.
- the [Iron - POI Excel Serwer](../poi-server) container.
- the [Clustered Cache](../ehcache) container.
- the [IBPM Mercury (HgDB)](../mercury-3.0) container.

Environment variables in composition:

| Name       | Container | Description |
|------------|-------------|-------------|
| POSTGRES_PASSWORD | postgres&#8209;db | main password for PostgreSQL administrator user |
| PGDATA | postgres&#8209;db | database' data files directory |
| HGDB_USER_PASSWORD | postgres&#8209;db activemq | password technical user for IBPM Mercury (HgDB) system |
| HGDB_NODES | activemq ehcache&#8209;node1 mercury&#8209;lb| value of count IBPM Mercury (HgDB) cluster nodes, default value: 1 |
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
| HGDB_URL_HOST | mercury&#8209;node1 | IBPM Mercury (HgDB) node URL host name (with domain) e.g. "mercury&#8209;docker.hgdb.org"  |
| HGDB_URL_PORT | mercury&#8209;node1 | IBPM Mercury (HgDB) node URL port number e.g. "8080"  |
| POI_SERVER_NAME | mercury&#8209;node1 | Iron - POI Excel Serwer host name - required for communication between IBPM Mercury (HgDB) and POI. Sample: "poi-server-node1" |
| LDAP_CONNECTION | mercury&#8209;node1 | LDAP Server connection URL - required for communication between IBPM Mercury (HgDB) and LDAP. Sample: "ldap://openldap:389" |
| LDAP_USERS_DN | mercury&#8209;node1 | Main LDAP tree with user entries e.g. "ou=People,dc=scisoftware,dc=pl" |
| LDAP_ROLES_DN | mercury&#8209;node1 | Main LDAP tree with group entries e.g. "ou=Groups,dc=scisoftware,dc=pl" |
| LDAP_CONNECTION_NAME | mercury&#8209;node1 | DN of technical user for connection definition  between IBPM Mercury (HgDB) and LDAP. Sample: "cn=FrontendAccount,ou=technical,dc=scisoftware,dc=pl" |
| LDAP_CONNECTION_PASSWD | mercury&#8209;node1 | Password of technical user for connection definition  between IBPM Mercury (HgDB) and LDAP. Sample: "secret" |
| POSTGRESQL_CONNECTION | mercury&#8209;node1 | PostgreSQL database connection definition. Value by pattern: <db_host_name>:<db_port>, e.g. "postgres-db:5432" |
| POSTGRESQL_PASSWD | mercury&#8209;node1 | password technical user for IBPM Mercury (HgDB) system |
| ACTIVEMQ_TCP_CONNECTION | mercury&#8209;node1 | Apache ActiveMQ TCP connection definition. Value by pattern: <mq_host_name>:<mq_port>, e.g. "activemq:61616"|
| SECURITY_TOKEN | mercury&#8209;node1 | Cluster token (`mercury.ws.security.token`), required: a long random value, the same in every node (generate it with `bin/generate-security-token.sh`). It authenticates the nodes to each other (SOAP and `/remoting`); external clients get their own tokens |
| EHCACHE_TERRACOTA_CONNECTION | mercury&#8209;node1 | Ehcache connection definition e.q. "ehcache-node1:9410/clustered" |
| SERVER_NAME | mercury&#8209;lb | IBPM Mercury (HgDB) host name without domain name |
| DOMAIN_NAME | mercury&#8209;lb | IBPM Mercury (HgDB) host domain name |
| HTTPS_PORT | mercury&#8209;lb | IBPM Mercury (HgDB) host port number |
| COUNTRY | mercury&#8209;lb | [SSL certificate country code](https://www.digicert.com/kb/ssl-certificate-country-codes.htm) e.q. 'US' for United States of America, 'PL' for Poland |
| STATE | mercury&#8209;lb | SSL certificate state name |
| CITY | mercury&#8209;lb | SSL certificate city name |
| ORG_NAME | mercury&#8209;lb | SSL certificate organization name |
| NGINX_CLIENT_MAX_BODY_SIZE | mercury&#8209;lb | maximum size of a request body (Nginx `client_max_body_size`), default `10m`. A larger request (for example a `saveList` of several thousand cases or a file uploaded for import) gets `HTTP 413 Request Entity Too Large`. The value is applied at every start of the container, also when the `nginx-conf` volume was initialised earlier. Accepted: a number with the suffix `k`, `m` or `g` (e.g. `64m`) |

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
| /opt/nginx/conf | mercury&#8209;lb | Nginx Load Balancer configuration files directory |
| /opt/nginx/html | mercury&#8209;lb | Nginx Load Balancer static pages files directory |
| /opt/certificate_center | mercury&#8209;lb | SSL certificate generator data directory |

