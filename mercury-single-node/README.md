# Single node IBPM Mercury Enterprise

Follow picture describes architecture of Single node IBPM Mercury Enterprise compose

![](../01_docs/01_single_node_compose.png)

## Run compose step-by-step

Definition of compose is in file [docker-compose.yml](docker-compose.yml).

### Step 1 - prepare volumes
Compose require volumes, where be stored system data. You should prepare follow volumes:

| Volume       | Sample location | Description |
|------------|-------------|-------------|
| nginx-conf | /d/mercury/nginx/conf | Configuration of IBPM Mercury (HgDB) load balancer |
| nginx-html | /d/mercury/nginx/html | Static HTML pages of IBPM Mercury (HgDB) load balancer e.g. custom error HTML pages 404.html|
| certificate_center | /d/mercury/certificate_center | Data for generation SSL Self-sign certificates |
| postgres-db | /d/mercury/postgres-db | PostgreSQL database data files |
| openldap | /d/mercury/openldap | OpenLDAP database data files|
| slapd-d | /d/mercury/slapd.d | OpenLDAP database configuration files |
| poi-server | /d/mercury/poi-server | Iron - POI Excel Server document repository folder |
| mercury-upload | /d/mercury/mercury-upload | IBPM Mercury (HgDB) document repository folder |
| mercury-lucene | /d/mercury/mercury-lucene | IBPM Mercury (HgDB) Lucene index data folder |

See section "volumes" in file [docker-compose.yml](docker-compose.yml), line 7:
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