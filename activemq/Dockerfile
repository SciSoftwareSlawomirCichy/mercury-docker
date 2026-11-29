# Obraz bazowy: Eclipse Temurin 17 (JDK 17 z bieżącymi poprawkami bezpieczeństwa) na RHEL UBI 9 minimal; glibc jest potrzebne, bo ActiveMQ i Terracotta używają natywnych binarek glibc. Zastępuje ringcentral/jdk:8u202 (JDK 8u202 z 2019 r.).
# Inny obraz bazowy (np. z lokalnego rejestru): docker build --build-arg BASE_IMAGE=...
ARG BASE_IMAGE=eclipse-temurin:17-jdk-ubi9-minimal
FROM ${BASE_IMAGE}
# narzędzia dla skryptów startowych i pobierania pakietów (useradd i groupadd pochodzą z shadow-utils; bash i curl są w obrazie bazowym)
RUN microdnf install -y unzip tar gzip shadow-utils procps-ng && microdnf clean all

ENV ACTIVEMQ_VERSION 5.19.12
ENV ACTIVEMQ apache-activemq-$ACTIVEMQ_VERSION
ENV ACTIVEMQ_TCP=61616 ACTIVEMQ_AMQP=5672 ACTIVEMQ_STOMP=61613 ACTIVEMQ_MQTT=1883 ACTIVEMQ_WS=61614 ACTIVEMQ_UI=8161

ENV ACTIVEMQ_HOME /opt/activemq
# Default value of count Mercury (HGDB) nodes
# Variable can use values:
# 1 - one node called "node1"
# 2 - two nodes: "node1" and "node2"
# 3 - three nodes: "node1", "node2" and "node3"
ENV HGDB_NODES 1
ENV POSTGRESQL_SERVER_NAME postgres-db
ENV HGDB_USER_PASSWORD mercury01
ENV MQ_ADMIN_PASSWORD admin
ENV MQ_USER_PASSWORD user

RUN set -x && \
    mkdir -p /opt && \
    echo "Pobieranie ActiveMQ" && \
    curl https://archive.apache.org/dist/activemq/$ACTIVEMQ_VERSION/$ACTIVEMQ-bin.tar.gz -o $ACTIVEMQ-bin.tar.gz

RUN tar xzf $ACTIVEMQ-bin.tar.gz -C  /opt && \
    ln -s /opt/$ACTIVEMQ $ACTIVEMQ_HOME && \
    groupadd -r activemq && useradd -r -M -g activemq -d $ACTIVEMQ_HOME activemq && \
    chown -R activemq:activemq /opt/$ACTIVEMQ && \
    chown -h activemq:activemq $ACTIVEMQ_HOME && \
    rm -rf /tmp/*


COPY conf/1_activemq.xml /opt/$ACTIVEMQ/conf/1_activemq.xml
COPY conf/2_activemq.xml /opt/$ACTIVEMQ/conf/2_activemq.xml
COPY conf/3_activemq.xml /opt/$ACTIVEMQ/conf/3_activemq.xml
COPY conf/jetty.xml /opt/$ACTIVEMQ/conf/jetty.xml
COPY conf/jetty-realm.properties.init /opt/$ACTIVEMQ/conf/jetty-realm.properties.init
COPY bin/startServer.sh /opt/$ACTIVEMQ/startServer.sh
RUN chmod a+x /opt/$ACTIVEMQ/startServer.sh
COPY lib/postgresql-42.7.14.jar /opt/$ACTIVEMQ/lib/postgresql-42.7.14.jar
RUN chown -R activemq:activemq /opt/$ACTIVEMQ && \
    chown -h activemq:activemq $ACTIVEMQ_HOME

USER activemq

WORKDIR $ACTIVEMQ_HOME
EXPOSE $ACTIVEMQ_TCP $ACTIVEMQ_AMQP $ACTIVEMQ_STOMP $ACTIVEMQ_MQTT $ACTIVEMQ_WS $ACTIVEMQ_UI

CMD ["/bin/sh", "-c", "./startServer.sh"]