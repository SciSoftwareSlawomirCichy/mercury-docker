# Clustered Cache (Terracotta) for IBPM Mercury (HgDB)

Distributed caching allows you to harness additional benefits of horizontal scale-out, without losing on low latency offered by local on-heap tiers.
You can read about that product on page [https://www.ehcache.org/documentation/3.10/clustered-cache.html](https://www.ehcache.org/documentation/3.10/clustered-cache.html).

## About project

The image contains the Terracotta server from the Ehcache clustered kit **3.10.8**, preconfigured for IBPM Mercury (HgDB). It is built on the official Eclipse Temurin 17 JDK image on Red Hat UBI 9 minimal: [eclipse-temurin](https://hub.docker.com/_/eclipse-temurin) (`eclipse-temurin:17-jdk-ubi9-minimal`). The base image can be replaced with `--build-arg BASE_IMAGE=...`. The image is published for the `linux/amd64` platform.

The image defined in this project is a part of docker composes:
- [mercury-single-node](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-single-node) - compose of single node cluster of IBPM Mercury (HgDB).
- [mercury-two-node-cluster](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-two-node-cluster) - compose of two-nodes cluster of IBPM Mercury (HgDB).
- [mercury-three-node-cluster](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-three-node-cluster) - compose of three-nodes cluster of IBPM Mercury (HgDB).

The compose of IBPM Mercury (HgDB) cluster requires the use of a shared cache in which temporary objects are stored to support system performance.

The start script of the image configures and activates the cluster itself (the Terracotta 3.10 kit uses dynamic configuration instead of `tc-config.xml`). Depending on two environment variables, ``HGDB_NODE`` and ``HGDB_NODES``, the container starts as a single server, or as a member of a group of two or three servers (one active and the others passive).

``HGDB_NODE`` environment variable is definition of node name and assume one of values:
- node1 (default value) - node called "node1", required host name of service is ``ehcache-node1`` (see sample command to run the service)
- node2 - node called "node2", required host name of service is ``ehcache-node2``
- node3 - node called "node3", required host name of service is ``ehcache-node3``

``HGDB_NODES`` environment variable is definition how many Terracotta servers form the cache cluster and assume one of values (it is NOT the number of Mercury nodes: the three-node Mercury cluster uses two servers, active and passive, so ``HGDB_NODES=2`` for ``ehcache-node1`` and ``ehcache-node2``):
- 1 (default value) - single server, variable ``HGDB_NODE`` can only take the value "node1"
- 2 - two servers (active and passive, HA), variable ``HGDB_NODE`` may take one of the following values: "node1" or "node2"
- 3 - three servers, variable ``HGDB_NODE`` may take one of the following values: "node1", "node2" or "node3"

With more than one server, ``node1`` waits for the other servers and activates the cluster. A server that restarts joins the running cluster again by itself.

## Trial images

The images published on Docker Hub are **trial images**: they let you quickly set up a DEV environment. For a production installation (your own base image, another database, your own JDBC driver, your own passwords and settings) build your own images from the [mercury-docker](https://github.com/SciSoftwareSlawomirCichy/mercury-docker) project. The installation packages that the image is built from are not public; ask for access at `info@scisoftware.pl` (start the subject with the prefix `[HgDB 3.0]`).

## Image tags

The tag is `mercury-hgdb-3.0-<Ehcache kit version>`, e.g. `scisoftware/ehcache:mercury-hgdb-3.0-3.10.8`.

## Ports

| Port | Description |
|------|-------------|
| 9410 | Terracotta server, clients connection (IBPM Mercury uses `ehcache-node1:9410/clustered`) |
| 9430 | Terracotta group port, communication between the servers |

## Run image

Environment variables:

| Name       | Description |
|------------|-------------|
| HGDB_NODE | definition of node name, default value: node1 |
| HGDB_NODES | definition how many Terracotta servers form the cache cluster, default value: 1 |
| TC_CLUSTER_NAME | (optional) name of the cluster, default value: mercury |
| TC_OFFHEAP_RESOURCES | (optional) off-heap resources, default value: primary-server-resource:1024MB,secondary-server-resource:96MB |
| TC_CLIENT_LEASE_DURATION | (optional) client lease duration, default value: 20s |
| TC_CLIENT_RECONNECT_WINDOW | (optional) client reconnect window, default value: 120s |
| TC_FAILOVER_PRIORITY | (optional) failover priority, default value: availability |
| TC_WAIT_SECONDS | (optional) time in seconds the first server waits for the other servers during the cluster start, default value: 300 |

For running the container based on the image you should use docker command (sample for single node):

- Linux

```bash
docker run -d --name mercury-ehcache-test --hostname ehcache-node1 \
 -p 9410:9410 \
 -e HGDB_NODE=node1 \
 -e HGDB_NODES=1 \
 scisoftware/ehcache:mercury-hgdb-3.0-3.10.8
```

- Windows, PowerShell

```powershell
docker run -d --name mercury-ehcache-test --hostname ehcache-node1 `
 -p 9410:9410 `
 -e HGDB_NODE=node1 `
 -e HGDB_NODES=1 `
 scisoftware/ehcache:mercury-hgdb-3.0-3.10.8
```

A cluster of two servers needs a common network and the host names `ehcache-node1` and `ehcache-node2`; see the compositions listed above.

## Source and documentation

The project sources, the compositions and the full documentation: [https://github.com/SciSoftwareSlawomirCichy/mercury-docker](https://github.com/SciSoftwareSlawomirCichy/mercury-docker).
