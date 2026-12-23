# Single node IBPM Mercury (HgDB)

Follow picture describes architecture of Single node IBPM Mercury (HgDB) compose

![](../01_docs/01_single_node_compose.png)

## Containers list

The composition consists of the following images:
- the [PostgreSQL](../postgresql) container.
- the [Apache ActiveMQ](../activemq) container.
- the [OpenLDAP](../openldap) container.
- the [Iron - POI Excel Serwer](../poi-server) container.
- the [Clustered Cache](../ehcache) container.
- the [IBPM Mercury (HgDB)](../mercury-3.0) container.
- the [IBPM Mercury (HgDB) LoadBalancer](../mercury-lb) container.

| Name     | Image | Depends on | Component | 
|------------|-------------|-------------|-------------|
| mercury-1 | ibpm/mercury-lb:mercury-hgdb-3.0 | mercury-node1-1 | IBPM Mercury LoadBalancer |
| mercury-node1-1 | ibpm/mercury:mercury-hgdb-3.0.5.1 | activemq&#8209;1<br/>poi&#8209;server&#8209;node1&#8209;1<br/>ehcache&#8209;node1&#8209;1<br/>postgres&#8209;db&#8209;1<br/>openldap&#8209;1  | IBPM Mercury (HgDB) (Single Node1) |
| poi-server-node1-1 | ibpm/poi-server:mercury-hgdb-3.0 | activemq&#8209;1 | Iron POI Excel Server (Single Node1) |
| ehcache-node1-1 | ibpm/ehcache:mercury-hgdb-3.0-3.10.8 | - | Ehcache Cluster (Single Node1) |
| activemq-1 | ibpm/activemq:mercury-hgdb-3.0-5.19.12 | postgres&#8209;db&#8209;1 |Apache Active MQ (Backend service) |
| postgres-db-1 | ibpm/postgres:mercury-hgdb-3.0 | - |PostgreSQL Database (Backend service) |
| openldap-1 | scisoftware/openldap:2.6.13-ubuntu-26.04 | - | OpenLDAP (Backend service) |

## PostgreSQL version and upgrading existing data

The PostgreSQL container of this composition is **PostgreSQL 17** (Mercury 3.0.4.20 and later; earlier releases used PostgreSQL 14). The data directory is not compatible between major versions, so an existing installation must migrate its data before the first start on the new images; see [PostgreSQL: upgrading the data](../postgresql/README.md#upgrading-the-data-from-postgresql-14) and the script `bin/postgres-migrate.sh`. A new installation needs no action.

## Run compose step-by-step

Sample definition of compose is in file [docker-compose.yml](docker-compose.yml).

### Step 1 - prepare volumes
Compose require volumes, where be stored system data. You should prepare follow volumes:

| Volume     | Container | Sample location | Description |
|------------|-------------|-------------|-------------|
| nginx&#8209;conf | mercury&#8209;1 | /d/mercury/nginx/conf | Configuration of IBPM Mercury (HgDB) load balancer |
| nginx&#8209;html | mercury&#8209;1 | /d/mercury/nginx/html | Static HTML pages of IBPM Mercury (HgDB) load balancer e.g. custom error HTML pages 404.html|
| certificate_center | mercury&#8209;1 | /d/mercury/certificate_center | Data for generation SSL Self&#8209;sign certificates |
| postgres&#8209;db | postgres&#8209;db&#8209;1 | /d/mercury/postgres&#8209;db | PostgreSQL database data files |
| openldap | openldap&#8209;1 | /d/mercury/openldap | OpenLDAP database data files|
| slapd&#8209;d | openldap&#8209;1 | /d/mercury/slapd.d | OpenLDAP database configuration files |
| poi&#8209;server | poi&#8209;server&#8209;node1&#8209;1 | /d/mercury/poi&#8209;server | Iron &#8209; POI Excel Server document repository folder |
| mercury&#8209;upload | mercury&#8209;node1&#8209;1 | /d/mercury/mercury&#8209;upload | IBPM Mercury (HgDB) document repository folder |
| mercury&#8209;lucene | mercury&#8209;node1&#8209;1 | /d/mercury/mercury&#8209;lucene | IBPM Mercury (HgDB) Lucene index data folder |

You can create volume following by instruction on docker documentation page [Use volumes](https://docs.docker.com/storage/volumes/) or change volumes definition in file [docker-compose.yml](docker-compose.yml) (see section "volumes" , line 7):
```
volumes:
  nginx-conf:
    driver: local
    driver_opts:
      o: bind
      type: none
      device: /d/mercury/nginx/conf
  nginx-html:
    driver: local
    driver_opts:
      o: bind
      type: none
      device: /d/mercury/nginx/html
  certificate_center:
    driver: local
    driver_opts:
      o: bind
      type: none
      device: /d/mercury/certificate_center
  postgres-db:
    driver: local
    driver_opts:
      o: bind
      type: none
      device: /d/mercury/postgres-db
  openldap:
    driver: local
    driver_opts:
      o: bind
      type: none
      device: /d/mercury/openldap
  slapd-d:
    driver: local
    driver_opts:
      o: bind
      type: none
      device: /d/mercury/slapd.d            
  poi-server:
    driver: local
    driver_opts:
      o: bind
      type: none
      device: /d/mercury/poi-server            
  mercury-upload:
    driver: local
    driver_opts:
      o: bind
      type: none
      device: /d/mercury/mercury-upload            
  mercury-lucene:
    driver: local
    driver_opts:
      o: bind
      type: none
      device: /d/mercury/mercury-lucene 
```

### Step 2 - set parameters for environment

Please set custom environment variables for compose by editing file [mercury-hgdb.env](mercury-hgdb.env). Required parameters are:

#### Base parameters

Protocol and host name definition.
| Variable       | Sample value | Description |
|------------|-------------|-------------|
| HGDB_URL_SCHEMA | https | IBPM Mercury (HgDB) node URL schema. Possible values: "http" or "https" |
| HGDB_URL_HOST | mercury&#8209;docker.hgdb.io | IBPM Mercury (HgDB) node URL host name (with domain) e.g. "mercury&#8209;docker.hgdb.io"  |
| HGDB_URL_PORT | 1443 | IBPM Mercury (HgDB) service URL port number e.g. "1443"  |

![](../01_docs/04_base_url_parameters.png)

#### SSL certificate configuration

| Variable       | Sample value | Description |
|------------|-------------|-------------|
| SERVER_NAME | mercury&#8209;docker | IBPM Mercury (HgDB) host name without domain name |
| DOMAIN_NAME | hgdb.io | IBPM Mercury (HgDB) host domain name |
| COUNTRY | PL | [SSL certificate country code](https://www.digicert.com/kb/ssl-certificate-country-codes.htm) e.q. 'US' for United States of America, 'PL' for Poland |
| STATE | pomorskie | SSL certificate state name |
| CITY | Bojano | SSL certificate city name |
| ORG_NAME | Sci Software | SSL certificate organization name |
| EMAIL | info@scisoftware.pl | SSL certificate contact email address |

![](../01_docs/05_SSL_certyficate.png)

#### System credentials

| Variable       | Description |
|------------|-------------|
| POSTGRES_PASSWORD | Main password for PostgreSQL administrator user |
| HGDB_USER_PASSWORD | Password database user for IBPM Mercury (HgDB) system |
| MQ_ADMIN_PASSWORD | ActiveMQ 'admin' user password, default value: admin |
| MQ_USER_PASSWORD | ActiveMQ 'user' user password, default value: user  |
| SECURITY_TOKEN | Cluster token (`mercury.ws.security.token`), required: a long random value, the same in every node (generate it with `bin/generate-security-token.sh`). It authenticates the nodes to each other (SOAP and `/remoting`); external clients get their own tokens |
| CMIS_OAUTH_CLIENT_ID | OAuth client (from MRC_LDAP_OAUTH_CONFIG) whose realm verifies Basic authentication in CMIS. Empty: the default demo client GIUPortalClient from mercury.properties is used (Bearer token always works). Both values must be set together |
| CMIS_OAUTH_CLIENT_SECRET | Secret of the OAuth client above. Do not store it in the repository |

#### LDAP init data

| Variable       | Sample value | Description |
|------------|-------------|-------------|
| LDAP_ORG_DC | scisoftware | Acronym of organization name e.g. "scisoftware" |
| LDAP_OLC_SUFFIX | dc=scisoftware,dc=pl | Main root DN (Distinguished Name); in DN should be used value of LDAP_ORG_DC variable as DC attribute by pattern: dc=${LDAP_ORG_DC},dc=example,dc=com; e.g. "dc=scisoftware,dc=pl" |
| LDAP_ROOT_CN | manager | Administrator (manager) user CN (Common Name) attribute e.g. "manager" |
| LDAP_ROOT_PASSWD | secret | Administrator (manager) user password |
| LDAP_TECHNICAL_USER_CN | FrontendAccount | Technical user name, with read privileges to all entries |
| LDAP_TECHNICAL_USER_PASSWD | secret | Technical user password, default value: "secret"|

See sample variables definition in file [mercury-hgdb.env](mercury-hgdb.env):
```
HGDB_URL_SCHEMA=https
HGDB_URL_HOST=mercury-docker.hgdb.io
HGDB_URL_PORT=1443

# SSL certificate data - START
SERVER_NAME=mercury-docker
DOMAIN_NAME=hgdb.io
COUNTRY=PL
STATE=pomorskie
CITY=Bojano
ORG_NAME=Sci Software
EMAIL=info@scisoftware.pl
# SSL certificate data - END

# System credentials - START
POSTGRES_PASSWORD=secret
HGDB_USER_PASSWORD=mercury01
MQ_ADMIN_PASSWORD=admin
MQ_USER_PASSWORD=user
SECURITY_TOKEN=<random token: run bin/generate-security-token.sh>
CMIS_OAUTH_CLIENT_ID=
CMIS_OAUTH_CLIENT_SECRET=
# System credentials - END

# LDAP init data - START
LDAP_ORG_DC=scisoftware
LDAP_OLC_SUFFIX=dc=scisoftware,dc=pl
LDAP_ROOT_CN=manager
LDAP_ROOT_PASSWD=secret
LDAP_TECHNICAL_USER_CN=FrontendAccount
LDAP_TECHNICAL_USER_PASSWD=secret
# LDAP init data - END

#####################################
# Don't change it - START
HGDB_NODES=1
HGDB_NODE=node1
# Don't change it - END
#####################################
``` 

### Step 3 - Start compose
Launching the compose by follow command line:
```
docker compose --env-file mercury-hgdb.env up
```

### Step 4 - Read the tokens of the startup service clients
On the first start with an empty database the server creates the service clients `admin` and `lu2hgdb-load` (the property `mercury.ws.security.bootstrapClients`) and writes their tokens **once** to the file `ws-clients-bootstrap.txt` (permissions `0600`) in the configuration directory of the `MASTER` node. The database keeps only a SHA-256 hash and the log does not contain the tokens, so read and save them now:

```
docker compose exec mercury-node1 cat /opt/mercury-3.0/config/ws-clients-bootstrap.txt
```

Every line is `client=token`. Store the tokens in a secret store and delete the file:

```
docker compose exec mercury-node1 rm /opt/mercury-3.0/config/ws-clients-bootstrap.txt
```

The file is in the file system of the container, so it disappears when the container is recreated. The clients are not created again (they exist in the table `COM_WS_CLIENTS`). If you lose a token, generate a new one on the page "Service clients" of the authentication application (`/mercury-gui-auth/ui/ws-clients`, the button "New token", the role `mrc-sysadmin`).
