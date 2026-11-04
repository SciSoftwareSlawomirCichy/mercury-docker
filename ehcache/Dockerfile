# Obraz bazowy: Eclipse Temurin 8 (JDK 8 z bieżącymi poprawkami bezpieczeństwa) na Alpine; zastępuje ringcentral/jdk:8u202 (JDK 8u202 z 2019 r.).
# Inny obraz bazowy (np. z lokalnego rejestru): docker build --build-arg BASE_IMAGE=...
ARG BASE_IMAGE=eclipse-temurin:8-jdk-alpine
FROM ${BASE_IMAGE}
# skrypty startowe używają bash (obraz Alpine go nie zawiera)
RUN apk add --no-cache bash curl unzip

ENV EHCACHE_VERSION 3.6.1
#ENV EHCACHE_VERSION 3.9.6
# Default name of Mercury (HGDB) node
# Variable can use values:
# node1 - one node called "node1"
# node2 - one node called "node2"
# node3 - one node called "node3"
ENV HGDB_NODE node1
# Default value of count Mercury (HGDB) nodes
# Variable can use values:
# 1 - one node called "node1"
# 2 - two nodes: "node1" and "node2"
# 3 - three nodes: "node1", "node2" and "node3"
ENV HGDB_NODES 1
ENV LANG=pl_PL.UTF-8 LC_ALL=pl_PL.UTF-8
ENV EHCACHE_SERVER_HOME /opt/ehcache-clustered-$EHCACHE_VERSION-kit/server

WORKDIR /opt
# Źródło pakietów: repozytorium raw w Nexusie albo hgdb.org (--build-arg PACKAGES_URL=...); curl -f przerywa budowę przy błędzie HTTP.
ARG PACKAGES_URL=http://nexus.scisoftware.local:8081/repository/mercury-docker-packages
RUN curl -fSL $PACKAGES_URL/ehcache-clustered-$EHCACHE_VERSION-kit.zip -o ehcache-clustered-$EHCACHE_VERSION-kit.zip
RUN unzip /opt/ehcache-clustered-$EHCACHE_VERSION-kit.zip
WORKDIR $EHCACHE_SERVER_HOME
 
COPY bin/startServer-$EHCACHE_VERSION.sh $EHCACHE_SERVER_HOME/bin/startServer.sh
RUN chmod a+x $EHCACHE_SERVER_HOME/bin/startServer.sh
COPY conf/1 $EHCACHE_SERVER_HOME/conf/1
COPY conf/2 $EHCACHE_SERVER_HOME/conf/2
COPY conf/3 $EHCACHE_SERVER_HOME/conf/3

RUN addgroup -S ehacache && adduser -S -H -G ehacache -h $EHCACHE_SERVER_HOME ehacache && \
    chown -R ehacache:ehacache $EHCACHE_SERVER_HOME && \
    chown -h ehacache:ehacache $EHCACHE_SERVER_HOME

RUN mkdir -p /opt/terracotta-node1-logs && chown -R ehacache:ehacache /opt/terracotta-node1-logs
RUN mkdir -p /opt/terracotta-node2-logs && chown -R ehacache:ehacache /opt/terracotta-node2-logs
RUN mkdir -p /opt/terracotta-node3-logs && chown -R ehacache:ehacache /opt/terracotta-node3-logs

USER ehacache
CMD ["/bin/sh", "-c", "bin/startServer.sh"]
