# Repository Charts

## Image pull secret

The images on Docker Hub (`scisoftware/*`) are public. By default `image.pullSecret` is empty and the charts add no `imagePullSecrets`, so no secret has to be created.

For a private registry (for example an internal Nexus set in `image.registry`) create the secret in the namespace of the release and pass its name:

```
kubectl create secret docker-registry <secret name>\
 --docker-server=<registry host[:port]>\
 --docker-username=<user>\
 --docker-password=<password>\
 -n <namespace>

helm install <release> ./<chart> --set image.pullSecret=<secret name>
```

## Memory configuration (chart `mercury-single-node`)

The chart sets memory `requests` and `limits` for every container (`values.yaml`, section `resources`), the JVM options of the Iron POI server (`javaOptions.poiServer`) and a soft anti-affinity that keeps the Mercury node away from the worker that runs PostgreSQL and the cache server (`affinity.mercuryNode`). The defaults assume **two worker nodes with 8 GB of RAM** (about 7.1 GiB allocatable). For smaller nodes reduce the values and the heap of the Mercury image (`-Xmx4098m`).

| Component | requests | limits | Remarks |
| :--- | :--- | :--- | :--- |
| `mercury-node1` | 5Gi | 6Gi | JVM `-Xms1536m -Xmx4098m` (G1); the rest of the limit is for the memory outside the heap (metaspace, threads, direct buffers, mapped Lucene index files) |
| `ehcache-node1` (Terracotta) | 1536Mi | 3Gi | JVM `-Xmx2049m` and 1024 MB of the off-heap `primary-server-resource` |
| `postgres-db` | 1Gi | 2Gi | `shared_buffers` 128MB, `max_connections` from `postgres.maxConnections` |
| `activemq` | 768Mi | 1536Mi | |
| `poi-server-node1` | 768Mi | 5Gi | the JVM has no `-Xmx` in the image, so the chart passes `-XX:MaxRAMPercentage=60.0` (3 GiB of heap, the rest of the limit is for off-heap memory of the cache and the JVM itself). The server keeps the pages of the whole export in memory until the file is written (200 000 cases need more than 1.3 GiB). Measured on 200 000 cases: with 4Gi and 65% consecutive exports were killed (`OOMKilled`), with 4Gi and 50% xlsx files were written 3-20 times slower (garbage collection of a 2 GiB heap), with 5Gi and 60% alternating xlsx and csv exports are stable (xlsx 22-37 s). Java 8 requires the decimal part |
| `openldap`, `mercury` (load balancer) | 64Mi / 32Mi | 256Mi / 128Mi | |

Why: the memory of the Mercury node grows with the number of saved cases (about 3.8 GiB after 67 000 cases). Without limits, loading 200 000 cases killed the Mercury pod with `OOMKilled` on a 6.4 GB worker that also ran PostgreSQL and the cache server. A limit makes the container that exceeds it the only victim, and `requests` together with the anti-affinity spread the pods over both workers (Mercury alone on one worker, the other components on the second one). An empty `{}` for a component switches its resources off.

## Files uploaded for import (chart `mercury-single-node`)

A file uploaded through `/rest/files/uploadPoiFile` is created by the Mercury server (user `mercury`, uid and gid 1000) with the permissions `rw-r-----` on the volume shared with the Excel (POI) server, which runs as `poiserver` (uid 998). The POI server must therefore use the group of the file. The chart sets for both pods `securityContext.fsGroup` (`fsGroup` in `values.yaml`, default 1000) and, for the POI pod, `runAsGroup` (the same gid) with `runAsUser` (`poiServerUid`, default 998; Kubernetes requires both). The supplementary group from `fsGroup` alone is not enough on an NFS server started with `--manage-gids`, because such a server ignores the supplementary groups sent by the client; the primary group (`runAsGroup`) is always passed. The values must match the user `mercury` (gid 1000) and `poiserver` (uid 998) of the images (the Dockerfiles create them with these fixed ids). In the Docker Compose files the POI service runs as `poiserver:1000` (`user:`).


## Three-node cluster (chart `mercury-three-node-cluster`)

The chart installs the cluster of the compose [mercury-three-node-cluster](../mercury-three-node-cluster): `mercury-node1` (role `MASTER`), `mercury-node2` and `mercury-node3` (`SLAVE`), each with its own Iron POI server (`poi-server-nodeN`) and volumes `poi-server-N`, `mercury-upload-N`, `mercury-lucene-N`. The Terracotta servers (`ehcache-node1`, `ehcache-node2`: active and passive, HA) are shared by the three nodes; their number is `ehcache.servers` (default 2), independent of the number of Mercury nodes. PostgreSQL (`max_connections=400`), ActiveMQ, OpenLDAP and the load balancer (`mercury`) are shared. The names of the persistent volumes start with `mercurythreenode-`, so the chart can run next to `mercury-single-node` (use another namespace and another `url.port`).

- The NFS directories must exist before the installation: the paths `nfsVolumes.poiServer.path`, `nfsVolumes.mercury.upload.path` and `nfsVolumes.mercury.lucene.path` are bases, the node `N` uses `<path>-N`.
- Start order (init containers instead of `depends_on`): `ehcache-nodeN` waits for `ehcache-node(N-1)`, `mercury-nodeN` waits for its dependencies and, for N > 1, for an HTTP answer of `mercury-node1` (the MASTER starts first, the SLAVEs then load in parallel; a TCP check is not enough, Tomcat opens port 8080 long before the application is up), the load balancer waits for all three Mercury nodes (nginx does not start when an upstream does not resolve).
- The resources (`values.yaml`, `resources`) are per component of one node; the whole cluster needs about 22.5 GiB of `requests` (3 x 5 GiB Mercury, 2 x 1.5 GiB Terracotta, 3 x 0.75 GiB POI and the shared services), so at least four 8 GB workers.
- The Services of the Mercury nodes expose the Tomcat Cluster port 4000 (replication of HTTP sessions); without it the sessions are not replicated between the nodes and the GUI asks for the login again after switching the node with `?n=nodeN`.
- Soft anti-affinity spreads the Mercury nodes and the Terracotta servers over the workers (`affinity.mercuryNode`, `affinity.ehcache`).
- The cluster token (`mercury.ws.security.token`, value `credentials.securityToken`) is generated by the chart when the value is empty: a random 64-character token on the first installation, kept on `helm upgrade` (read back from the ConfigMap `mercury-hgdb`). It is the same in every node. Set your own with `--set credentials.securityToken=...` if it must be known in advance. External clients of SOAP and `/remoting` have their own tokens, not this one.

```
helm install mercury ./mercury-three-node-cluster -n mercury-cluster -f values-k8s-test.yaml
```

## First start: tokens of the startup service clients (both charts)

On the first start on an empty database the node `mercury-node1` (the `MASTER`) creates the service clients `admin` and `lu2hgdb-load` and writes their tokens **once** to `/opt/mercury-3.0/config/ws-clients-bootstrap.txt` (permissions `0600`). They are not in the log and the database keeps only a hash, so read and save them right after the first start, then delete the file:

```
kubectl -n <namespace> exec deploy/mercury-node1 -c mercury-node1 -- cat /opt/mercury-3.0/config/ws-clients-bootstrap.txt
kubectl -n <namespace> exec deploy/mercury-node1 -c mercury-node1 -- rm /opt/mercury-3.0/config/ws-clients-bootstrap.txt
```

The file disappears when the pod is recreated and the clients are not created again. A lost token is replaced on the page "Service clients" of the authentication application (the button "New token", the role `mrc-sysadmin`). The cluster token (`credentials.securityToken`) is a separate secret kept in the ConfigMap `mercury-hgdb`.
