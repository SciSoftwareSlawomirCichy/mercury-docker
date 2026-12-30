# IBPM Mercury (HgDB) Load Balancer

Image of container with preconfigured Nginx. Nginx is a web server that can also be used as a reverse proxy, load balancer, mail proxy and HTTP cache, so is used as a proxy and load balancer to access the IBPM Mercury (HgDB) cluster nodes. You can read about that product on page [https://www.nginx.com/](https://www.nginx.com/).

## About project

The image is built on the official AlmaLinux 9 image available on DockerHub: [AlmaLinux](https://hub.docker.com/_/almalinux) (compatible with RHEL 9). The base image can be replaced with `--build-arg BASE_IMAGE=...`. The image is published for the `linux/amd64` platform.

The image defined in this project is a part of docker composes:
- [mercury-single-node](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-single-node) - compose of single node cluster of IBPM Mercury (HgDB).
- [mercury-two-node-cluster](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-two-node-cluster) - compose of two-nodes cluster of IBPM Mercury (HgDB).
- [mercury-three-node-cluster](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-three-node-cluster) - compose of three-nodes cluster of IBPM Mercury (HgDB).

The image contains three predefined Nginx configurations for a single, two and three node cluster; the one in use is selected by the ``HGDB_NODES`` environment variable. The container creates its configuration and a self-signed SSL certificate on the first start (when the volume `/opt/nginx/conf` is empty), using the variables described below. For production use your own certificate.

## Trial images

The images published on Docker Hub are **trial images**: they let you quickly set up a DEV environment. For a production installation (your own base image, another database, your own JDBC driver, your own passwords and settings) build your own images from the [mercury-docker](https://github.com/SciSoftwareSlawomirCichy/mercury-docker) project.

## Image tags

The tag is `mercury-hgdb-3.0`, e.g. `scisoftware/mercury-lb:mercury-hgdb-3.0`.

## Pinning a request to one node (`n=<node>`)

By default Nginx balances the traffic (round robin) between all nodes. The administration pages (logger levels, index secretaries, Lucene queries monitor) describe **one node**, so a request can be pinned to a node with the parameter `n`:

| Request | Effect |
| :--- | :--- |
| `https://<host>:<port>/mercury-ws-app/?n=node2` | the request goes to `node2` and the cookie `hgdb_node=node2` is set, so all following requests of the browser go to `node2` too |
| `...?n=node3` | switches to another node (the parameter has priority over the cookie) |
| `...?n=auto` (or `n=all`) | deletes the cookie and goes back to the load balancing |
| no parameter | the cookie decides; without the cookie the traffic is balanced |

Only the node names of the given configuration are accepted. The pinning is not a security feature: every client can choose a node.

While a node restores its Lucene index from a backup, it answers client requests with `503 Service Unavailable`; the load balancer then repeats the request on another node and skips the node for 30 seconds.

## Upgrading an existing installation

The container creates its configuration (`conf.d/mercury.conf`, certificates) **only when the `nginx-conf` volume is empty**. A new image on an existing volume keeps the old configuration, so new features of the configuration (e.g. the `n=<node>` parameter) do not work. Empty the volume and restart the container, or replace `conf.d/mercury.conf` by hand with the file of the given number of nodes (see the [GitHub project](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-lb)).

## Build image
For building the image you should use docker command:

```bash
docker build -f Dockerfile -t scisoftware/mercury-lb:mercury-hgdb-3.0-<version> .
```

## Run compose
Launching the container is possible only within the compose together with the other containers of IBPM Mercury (HgDB): [IBPM Mercury (HgDB)](https://hub.docker.com/r/scisoftware/mercury), [PostgreSQL](https://hub.docker.com/r/scisoftware/postgres), [Apache ActiveMQ](https://hub.docker.com/r/scisoftware/activemq), [OpenLDAP](https://hub.docker.com/r/scisoftware/openldap), [Iron - POI Excel Server](https://hub.docker.com/r/scisoftware/poi-server) and [Clustered Cache](https://hub.docker.com/r/scisoftware/ehcache). Ready compositions are in the [GitHub project](https://github.com/SciSoftwareSlawomirCichy/mercury-docker).

Environment variables of the load balancer container (`mercury`):

| Name       | Description |
|------------|-------------|
| HGDB_NODES | count of IBPM Mercury (HgDB) cluster nodes (1, 2 or 3), default value: 1 |
| SERVER_NAME | IBPM Mercury (HgDB) host name without domain name, default value: mercury-docker |
| DOMAIN_NAME | IBPM Mercury (HgDB) host domain name, default value: hgdb.io |
| HTTPS_PORT | IBPM Mercury (HgDB) host port number, default value: 1443 |
| COUNTRY | [SSL certificate country code](https://www.digicert.com/kb/ssl-certificate-country-codes.htm) e.g. 'US', 'PL' (default PL) |
| STATE | SSL certificate state name |
| CITY | SSL certificate city name |
| ORG_NAME | SSL certificate organization name |
| NGINX_CLIENT_MAX_BODY_SIZE | maximum size of a request body (Nginx `client_max_body_size`), default `10m`. A larger request (for example a file uploaded for import) gets `HTTP 413 Request Entity Too Large`. Accepted: a number with the suffix `k`, `m` or `g` (e.g. `64m`) |

Required volumes:

| Name       | Description |
|------------|-------------|
| /opt/nginx/conf | Nginx Load Balancer configuration files directory |
| /opt/nginx/html | Nginx Load Balancer static pages files directory |
| /opt/certificate_center | SSL certificate generator data directory |

Ports: 80 (HTTP) and 443 (HTTPS).

## Source and documentation

The project sources, the compositions and the full documentation: [https://github.com/SciSoftwareSlawomirCichy/mercury-docker](https://github.com/SciSoftwareSlawomirCichy/mercury-docker).
