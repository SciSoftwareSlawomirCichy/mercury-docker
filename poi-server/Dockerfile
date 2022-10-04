FROM ringcentral/jdk:8u202

# Default name of Mercury (HGDB) node
# Variable can use values:
# node1 - one node called "node1"
# node2 - one node called "node2"
# node3 - one node called "node3"
ENV HGDB_NODE=node1
ENV POI_SERVER_HOME /opt/poi-server
ENV POI_SERVER_NAME poi-server
ENV POI_SERVER_VERSION 4.0.5-SNAPSHOT
ENV LANG=pl_PL.UTF-8 LC_ALL=pl_PL.UTF-8

RUN mkdir -p $POI_SERVER_HOME \
 && curl https://hgdb.org/mercury-docker-packages/poi-toolkit-$POI_SERVER_VERSION.zip -o $POI_SERVER_HOME/poi-toolkit-$POI_SERVER_VERSION.zip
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
COPY conf/log4j.properties $POI_SERVER_HOME/conf/log4j.properties
COPY conf/node1.properties $POI_SERVER_HOME/conf/node1.properties
COPY conf/node2.properties $POI_SERVER_HOME/conf/node2.properties
COPY conf/node3.properties $POI_SERVER_HOME/conf/node3.properties

RUN addgroup -S poiserver && adduser -S -H -G poiserver -h $POI_SERVER_HOME poiserver \ 
 && chown -R poiserver:poiserver $POI_SERVER_HOME \
 && chown -h poiserver:poiserver $POI_SERVER_HOME \
 && mkdir -p /opt/poi-server/data \
 && chown -R poiserver:poiserver /opt/poi-server/data

VOLUME /opt/poi-server/data
USER poiserver
CMD ["/bin/sh", "-c", "bin/startServer.sh startOnConsole"]
EXPOSE 10090
