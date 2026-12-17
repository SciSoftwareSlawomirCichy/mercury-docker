# ![](01_docs/logo_48x48.png) Mercury DB (HgDB) 3.0 for Docker

> IBPM Mercury DB (HgDB) is a service server (SOAP and REST) that allows you to manage any objects, also called cases. Its engine is based on the relational SQL model (data is stored in a relational database). The combination of objects and relationships allows you to use Mercury DB as an object database supporting ACID (Atomicity, Consistency, Isolation, Durability) transactions as well as integrating it with traditional BI (Business Intelligence) systems for business data analysis. It connects the world of NoSQL databases (such as ElasticSearch, Mongo DB) with the world of relational databases (Oracle, DB2, PostgreSQL, MySQL). The commercial version of the server is distributed by  IBPM. The website was created to promote awareness of the solution among mobile and web application developers. The articles will include API descriptions, good practices of using the system and news, development plans and interesting facts related to the implementation of both the server and its clients.

| Project name | Akronym | Last version | Code inspection | 
|--------------|--------------|--------------|--------------|
| Mercury DB (HgDB) 3.0 | HgDB | 3.0.5.1 | ![Quality Gate Status](https://sonarcloud.io/api/project_badges/measure?project=io.hgdb%3Amercury&metric=alert_status) | 

:point_right: IBPM Mercury DB (HgDB) was created out of the need to effectively register, search, compare and audit data that is used during the operation of process applications in the company.

:point_right: IBPM Mercury DB (HgDB) can act as a data repository for process applications (in particular IBM Business Process Manager ), a repository independent of the systems existing in the organization, a unified data repository for applications internally created in the organization (e.g. when we want to manage any data, we do not have a dedicated system and we create a solution within the organization, and we want the data to be safe and stored in a uniform manner for each application). 

:point_right: IBPM Mercury DB (HgDB) is applicable wherever the data model changes dynamically as a result of application development. It provides constant access to data in all implemented models. It does not require data migration to new versions of data storage structures. The engine for identifying the types of stored objects performs the task of building ontologies, creates their new versions and links between them. The ability to define alternative field nomenclature allows you to create universal relationships between data from different systems.

:point_right: IBPM Mercury DB (HgDB) data repository stores metadata about the types of objects as well as the method of their presentation on  web forms and mobile applications. Therefore, it is an ideal solution for the implementation of the mechanisms of their automatic generation, dynamic presentation of data to the end user.

:point_right: More about project and product you can read on [Mercury DB (HgDB) 3.0](https://hgdb-org.translate.goog/?_x_tr_sl=pl&_x_tr_tl=en&_x_tr_hl=pl&_x_tr_pto=wapp) page.

## Prerequisites

- Installed Docker Engine
- Installed Docker Compose

### Docker Engine

[Docker Engine](https://docs.docker.com/engine/) is an open source containerization technology for building and containerizing your applications. Docker Engine acts as a client-server application with:

- A server with a long-running daemon process dockerd.
- APIs which specify interfaces that programs can use to talk to and instruct the Docker daemon.
- A command line interface (CLI) client docker.

The CLI uses Docker APIs to control or interact with the Docker daemon through scripting or direct CLI commands. Many other Docker applications use the underlying API and CLI. The daemon creates and manage Docker objects, such as images, containers, networks, and volumes.

Go to [Docker Engine installation overview](https://docs.docker.com/engine/install/) page to learn how to install it on various system platforms.

### Docker Compose

[Compose](https://docs.docker.com/compose/) is a tool for defining and running multi-container Docker applications. With Compose, you use a YAML file to configure your application’s services. Then, with a single command, you create and start all the services from your configuration.

Go to [Docker Compose installation overview](https://docs.docker.com/compose/install/) page to learn how to install it on various system platforms.


## Download images from dockerhub

The composition consists of the following images:
- the [PostgreSQL](https://hub.docker.com/repository/docker/scisoftware/postgres) container.
```
docker pull scisoftware/postgres:mercury-hgdb-3.0-17
```
- the [Apache ActiveMQ](https://hub.docker.com/repository/docker/scisoftware/activemq) container.
```
docker pull scisoftware/activemq:mercury-hgdb-3.0-5.19.12
```
- the [OpenLDAP](https://hub.docker.com/r/scisoftware/openldap) container (image from the `docker-openldap` repository).
```
docker pull scisoftware/openldap:2.6.13-ubuntu-26.04
```
- the [Iron - POI Excel Serwer](https://hub.docker.com/repository/docker/scisoftware/poi-server) container.
```
docker pull scisoftware/poi-server:mercury-hgdb-3.0-4.1.0.5
```
- the [Clustered Cache](https://hub.docker.com/repository/docker/scisoftware/ehcache) container.
```
docker pull scisoftware/ehcache:mercury-hgdb-3.0-3.10.8
```
- the [IBPM Mercury (HgDB)](https://hub.docker.com/repository/docker/scisoftware/mercury) container.
```
docker pull scisoftware/mercury:mercury-hgdb-3.0.5.1
```
- the [IBPM Mercury (HgDB) LoadBalancer](https://hub.docker.com/repository/docker/scisoftware/mercury-lb) container.
```
docker pull scisoftware/mercury-lb:mercury-hgdb-3.0
```

## Run IBPM Mercury (HgDB) as Docker Compose

Download **mercury-docker** project as [ZIP file](https://github.com/IBPM-S-A/mercury-docker/archive/refs/heads/main.zip) or use git command.
This project has three sample compose definitions in follow folders:
- [mercury-single-node](mercury-single-node) - compose of single node of IBPM Mercury (HgDB).
- [mercury-two-node-cluster](mercury-two-node-cluster) - compose of two-nodes cluster of IBPM Mercury (HgDB).
- [mercury-three-node-cluster](mercury-three-node-cluster) - compose of three-nodes cluster of IBPM Mercury (HgDB).

In the folders there are README.md files with a described instruction (step by step) on how to run the selected docker compose.

## License key request

With the first launch of the product, a Trial license key is generated, which allows for 30 days of use. The key is stored in the main database, so it is the same on every node of the cluster. In a cluster only the MASTER node (`HGDB_ROLE=MASTER`, `mercury-node1`) creates it, and the SLAVE nodes are started after the MASTER answers (compose: `depends_on` with `service_healthy`; Helm: the `wait-for-master` init container), so they read the key created by the MASTER. If you already have a license key file at `/opt/mercury-3.0/lucene/LicenseKey.txt`, the MASTER imports it into an empty database instead of creating a Trial key. If you want to use the product, register it by sending an email to mercury-key-registration@ibpm.pro. Send a message based on the following pattern, providing the necessary registration data:
```
Name/Company name: Your name or name of your organization (company)
Technical contact: Name of person and address e-mail for technical contact to you / your organization
Bill contact: Name of the person and e-mail address to contact you / your organization in order to carry out financial settlements related to the use of the product.
License type: Choose one of the license types: COMMUNITY, SINGLE_NODE, ENTERPRISE
```
In response, you will receive a license key (a text file). Install it once, for the whole cluster: log in as a user with the `mrc-sysadmin` role, open the page `/mercury-ws-app/admin/license` ("License key"), paste the text of the key and submit. The key is saved in the database, every node reloads it and writes it to its own file `/opt/mercury-3.0/lucene/LicenseKey.txt` (the previous file is kept as a `.bak` copy). The page also shows the history of keys and lets you go back to an earlier key. You do not need to copy the file to the containers or restart them.

# License

©2022 Sci Software Sławomir Cichy All rights reserved.
------

Following license types are available on IBPM Mercury DB (HgDB) for Docker:
- **TRIAL** - free, 
- **COMMUNITY** - free, only registration required
- **SINGLE_NODE** - paid license, please contact with mercury-key-registration@ibpm.pro for more details.
- **ENTERPRISE** - paid license, please contact with mercury-key-registration@ibpm.pro for more details.

Comparison of license types:
| | TRIAL | COMMUNITY | SINGLE_NODE | ENTERPRISE | 
|------|------|------|------|------|
| Expiration interval | 30 days | unlimited | unlimited | unlimited |
| Node counter | max. 3 |  max. 1 |  max. 1 | max. 16 | 
| Node names | node1[,node2,node3] | node1 |  node1| node1[,node2,...,node16] | 
| Support | no |  no |  yes | yes | 







