# Repository Charts

Adding registry docker.io with images by ``kubectl`` command:

```
kubectl create secret docker-registry docker-hub\
 --docker-server=docker.io\
 --docker-username=slawas\
 --docker-password=*****\
 --docker-email=slawas@slawas.pl\
 -n default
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
