# Obraz bazowy: Eclipse Temurin 17 (JDK 17 z bieżącymi poprawkami bezpieczeństwa) na RHEL UBI 9 minimal; glibc jest potrzebne, bo ActiveMQ i Terracotta używają natywnych binarek glibc. Zastępuje ringcentral/jdk:8u202 (JDK 8u202 z 2019 r.).
# Inny obraz bazowy (np. z lokalnego rejestru): docker build --build-arg BASE_IMAGE=...
ARG BASE_IMAGE=eclipse-temurin:17-jdk-ubi9-minimal
FROM ${BASE_IMAGE}
# narzędzia dla skryptów startowych i pobierania pakietów (useradd i groupadd pochodzą z shadow-utils; bash i curl są w obrazie bazowym)
RUN microdnf install -y unzip tar gzip shadow-utils procps-ng dejavu-sans-fonts && microdnf clean all

# Default name of Mercury (HGDB) node
# Variable can use values:
# node1 - one node called "node1"
# node2 - one node called "node2"
# node3 - one node called "node3"
ENV HGDB_NODE=node1
ENV POI_SERVER_HOME=/opt/poi-server
ENV POI_SERVER_NAME=poi-server
ENV POI_STOP_PASSWORD=admin01
ENV POI_HOST_NAME=localhost
ARG POI_SERVER_VERSION=4.1.0.11
# UTF-8 bez pakietu językowego (UBI minimal ma tylko angielskie ustawienia regionalne; C.UTF-8 wystarcza kontenerowi)
ENV LANG=C.UTF-8 LC_ALL=C.UTF-8
ENV APP_VERSION=${POI_SERVER_VERSION}

# Źródło pakietów: repozytorium raw w Nexusie albo hgdb.org (--build-arg PACKAGES_URL=...); curl -f przerywa budowę przy błędzie HTTP.
ARG PACKAGES_URL=https://nexusrepo.scisoftware.pl/repository/mercury-docker-packages
ARG NEXUS_USER
ARG NEXUS_PASS
RUN mkdir -p $POI_SERVER_HOME \
 && curl -fSL -u "${NEXUS_USER}:${NEXUS_PASS}" $PACKAGES_URL/poi-toolkit-$POI_SERVER_VERSION.zip -o $POI_SERVER_HOME/poi-toolkit-$POI_SERVER_VERSION.zip
WORKDIR $POI_SERVER_HOME
RUN unzip poi-toolkit-$POI_SERVER_VERSION.zip \
 && rm -rf $POI_SERVER_HOME/data \
 && mkdir -p $POI_SERVER_HOME/data-init
COPY data/jasperreports $POI_SERVER_HOME/data-init/jasperreports
COPY data/jaspertemplates $POI_SERVER_HOME/data-init/jaspertemplates
COPY data/*.xlsx $POI_SERVER_HOME/data-init

 
COPY bin/startServer.sh $POI_SERVER_HOME/bin/startServer.sh
RUN chmod a+x $POI_SERVER_HOME/bin/startServer.sh
COPY conf/ssl/* $POI_SERVER_HOME/conf/ssl
COPY conf/logback.xml $POI_SERVER_HOME/conf/logback.xml
COPY conf/node1.properties $POI_SERVER_HOME/conf/node1.properties
COPY conf/node2.properties $POI_SERVER_HOME/conf/node2.properties
COPY conf/node3.properties $POI_SERVER_HOME/conf/node3.properties

# stałe uid i gid (998), od których zależy chart (poiServerUid) i uprawnienia do plików importu (obserwacja 180)
RUN groupadd -r -g 998 poiserver && useradd -r -u 998 -M -g poiserver -d $POI_SERVER_HOME poiserver \
 && chown -R poiserver:poiserver $POI_SERVER_HOME \
 && chown -h poiserver:poiserver $POI_SERVER_HOME \
 && mkdir -p /opt/poi-server/data \
 && chown -R poiserver:poiserver /opt/poi-server/data

VOLUME /opt/poi-server/data
USER poiserver
CMD ["/bin/sh", "-c", "bin/startServer.sh startOnConsole"]
EXPOSE 10090
