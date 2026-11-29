# Clustered Cache

Distributed caching allows you to harness additional benefits of horizontal scale-out, without losing on low latency offered by local on-heap tiers.
You can read about that product on page [https://www.ehcache.org/documentation/3.5/clustered-cache.html](https://www.ehcache.org/documentation/3.5/clustered-cache.html).

## About project

The image definition basing on the official Eclipse Temurin 8 JDK image (Alpine) available on DockerHub: [eclipse-temurin](https://hub.docker.com/_/eclipse-temurin). The base image can be replaced with `--build-arg BASE_IMAGE=...`.

The image defined in this project is a part of docker composes:
- [mercury-single-node](../mercury-single-node) - compose of single node cluster of IBPM Mercury (HgDB).
- [mercury-two-node-cluster](../mercury-two-node-cluster) - compose of two-nodes cluster of IBPM Mercury (HgDB).
- [mercury-three-node-cluster](../mercury-three-node-cluster) - compose of three-nodes cluster of IBPM Mercury (HgDB).

The compose of IBPM Mercury (HgDB) cluster requires the use of a shared cache in which temporary objects are stored to support system performance.

The image contains six predefined configurations to support a single, two and three node IBM Mercury Enterprise cluster, respectively. The appropriate configuration is selected on values of two  environment variables: ``HGDB_NODE`` and ``HGDB_NODES``. 

``HGDB_NODE`` environment variable is definition of node name  and assume one of values:
- node1 (default value) - node called "node1", required host name of service is ``ehcache-node1`` (see sample command to run the service)
- node2 - node called "node2", required host name of service is ``ehcache-node2``
- node3 - node called "node3", required host name of service is ``ehcache-node3``

``HGDB_NODES`` environment variable is definition how many Terracotta servers form the cache cluster and assume one of values (it is NOT the number of Mercury nodes: the three-node Mercury cluster uses two servers, active and passive, so ``HGDB_NODES=2`` for ``ehcache-node1`` and ``ehcache-node2``):
- 1 (default value) - single server, variable ``HGDB_NODE``can only take the value "node1"
- 2 - two servers (active and passive, HA), variable ``HGDB_NODE`` may take one of the following values: "node1" or "node2"
- 3 - three servers, variable ``HGDB_NODE`` may take one of the following values: "node1", "node2" or "node3"

## Build image
For building the image you should use docker command:

```
docker build -f Dockerfile --no-cache -t ibpm/ehcache:mercury-hgdb-3.0-3.10.8 .
```
where ``mercury-hgdb-3.0`` tag name is required by compositions (see composition definitions).

## Run image

Required environment variables:

| Name       | Description |
|------------|-------------|
| HGDB_NODE | definition of node name, default value: node1 |
| HGDB_NODES | definition how many nodes of IBPM Mercury (HGDB) cluster is used in compose, default value: 1 |

For running the container based on the image you should use docker command (sample for single node):

- Linux

```
docker run -d --name mercury-ehcache-test --hostname ehcache-node1 \
 -p 9410:9410 \
 -e HGDB_NODE=node1 \
 -e HGDB_NODES=1 \
 ibpm/ehcache:mercury-hgdb-3.0-3.10.8
```

- Windows, PowerShell

```
docker run -d --name mercury-ehcache-test --hostname ehcache-node1 `
 -p 9410:9410 `
 -e HGDB_NODE=node1 `
 -e HGDB_NODES=1 `
 ibpm/ehcache:mercury-hgdb-3.0-3.10.8

```