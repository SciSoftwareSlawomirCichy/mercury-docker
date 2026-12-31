# Obraz bazowy: AlmaLinux 9 (zgodny z RHEL 9, wspierany do 2032, aktualizowany co miesiąc). CentOS 8 jest po końcu wsparcia.
# Inny obraz bazowy (np. z lokalnego rejestru): docker build --build-arg BASE_IMAGE=...
ARG BASE_IMAGE=almalinux:9
FROM ${BASE_IMAGE}

RUN dnf install -y unzip sudo net-tools tar gzip hostname shadow-utils glibc-langpack-pl \
 && dnf clean all \
 && rm -rf /var/cache/dnf

ENV LANG=pl_PL.UTF-8

# Default name of Mercury (HGDB) node
# Variable can use values:
# node1 - one node called "node1"
# node2 - one node called "node2"
# node3 - one node called "node3"
ENV HGDB_NODE=node1
ENV HOST_NAME=mercury-node1
ENV HGDB_HOME=/opt/mercury-3.0
ENV HGDB_VERSION=3.0.5.1.POSTGRESQL.20261217
ENV HGDB_IS_CLUSTER=false
# Tomcat Cluster (replikacja sesji HTTP, zadanie 227): lista hostów wszystkich węzłów po przecinku (razem z tym); puste = wyłączony
ENV TOMCAT_CLUSTER_MEMBERS="" TOMCAT_CLUSTER_PORT=4000
ENV HGDB_ROLE=MASTER
ENV HGDB_HA_GROUP=hgdbsample
ENV HGDB_URL_SCHEMA=http
ENV HGDB_URL_HOST=mercury-node1
ENV HGDB_URL_PORT=8080

ENV POI_SERVER_NAME=poi-server-node1
ENV HGDB_POI_SERVER_VERSION=4.1.0.11
ENV TOMCAT_HOME=/opt/mercury-3.0/apache-tomcat
ENV TOMCAT_VERSION=9.0.123
ENV JAVA_HOME=/opt/mercury-3.0/java
ENV JAVA_VERSION=17.0.21.1+2
ENV JAVA_PACKAGE=OpenJDK17U-jdk_x64_linux_hotspot_17.0.21.1_2.tar.gz
ENV LDAP_CONNECTION="ldap://openldap:389" LDAP_USERS_DN="ou=People,dc=scisoftware,dc=pl" LDAP_ROLES_DN="ou=Groups,dc=scisoftware,dc=pl"
ENV LDAP_CONNECTION_NAME=cn=FrontendAccount,ou=technical,dc=scisoftware,dc=pl
ENV LDAP_CONNECTION_PASSWD=secret
ENV POSTGRESQL_CONNECTION="postgres-db:5432" POSTGRESQL_USER="mercury" POSTGRESQL_PASSWD="secret"
ENV POSTGRESQL_POOL_MAX_TOTAL=140 POSTGRESQL_POOL_COMMON_MAX_TOTAL=40 POSTGRESQL_POOL_LDAP_MAX_TOTAL=20
ENV ACTIVEMQ_TCP_CONNECTION="activemq:61616"
ENV EHCACHE_TERRACOTA_CONNECTION=ehcache-node1:9410/clustered

# Źródło pakietów (Tomcat, JDK, pakiet instalacyjny): repozytorium raw w Nexusie albo hgdb.org (--build-arg PACKAGES_URL=...).
# curl -f przerywa budowę przy błędzie HTTP (bez -f strona błędu zostałaby zapisana jako plik archiwum).
ARG PACKAGES_URL=https://nexusrepo.scisoftware.pl/repository/mercury-docker-packages
ARG NEXUS_USER
ARG NEXUS_PASS

RUN mkdir -p $HGDB_HOME/poi-data $HGDB_HOME/upload \
 && curl -fSL -u "${NEXUS_USER}:${NEXUS_PASS}" $PACKAGES_URL/apache-tomcat-${TOMCAT_VERSION}.tar.gz -o $HGDB_HOME/apache-tomcat-${TOMCAT_VERSION}.tar.gz \
 && curl -fSL -u "${NEXUS_USER}:${NEXUS_PASS}" $PACKAGES_URL/$JAVA_PACKAGE -o $HGDB_HOME/$JAVA_PACKAGE \
 && curl -fSL -u "${NEXUS_USER}:${NEXUS_PASS}" $PACKAGES_URL/mercury-install-package-${HGDB_VERSION}.zip -o $HGDB_HOME/mercury-install-package-${HGDB_VERSION}.zip
ADD docker-init-config $HGDB_HOME/docker-init-config

WORKDIR $HGDB_HOME
RUN tar xzf $JAVA_PACKAGE \
 && mv jdk-${JAVA_VERSION} java \
 && tar xzf apache-tomcat-${TOMCAT_VERSION}.tar.gz \
 && mv apache-tomcat-${TOMCAT_VERSION} apache-tomcat \
 && unzip mercury-install-package-${HGDB_VERSION}.zip \
 && rm -f $HGDB_HOME/lib/postgresql-*.jar $HGDB_HOME/jdbcdrivers/postgresql-*.jar \
 && cp $HGDB_HOME/docker-init-config/jdbcdrivers/postgresql-42.7.14.jar $HGDB_HOME/lib/ \
 && cp $HGDB_HOME/docker-init-config/jdbcdrivers/postgresql-42.7.14.jar $HGDB_HOME/jdbcdrivers/

RUN cp -f $HGDB_HOME/docker-init-config/bin/* $HGDB_HOME/bin \ 
 && chmod 555 $HGDB_HOME/bin/* \ 
 && cp -f $HGDB_HOME/docker-init-config/etc/sudoers /etc/sudoers \  
 && chmod 440 /etc/sudoers \
 && cp -f $HGDB_HOME/docker-init-config/apache-tomcat/bin/* $TOMCAT_HOME/bin \ 
 && cp -f $HGDB_HOME/docker-init-config/apache-tomcat/conf/* $TOMCAT_HOME/conf \ 
 && cp -f $HGDB_HOME/docker-init-config/apache-tomcat/lib/* $TOMCAT_HOME/lib \
 && chmod 555 $TOMCAT_HOME/bin/setenv.sh \
 && chmod 660 $TOMCAT_HOME/conf/context.xml.docker-init \
 && chmod 660 $TOMCAT_HOME/conf/* \
 && rm -rf $TOMCAT_HOME/webapps/* \
 && cp $HGDB_HOME/installableApps/*.war $TOMCAT_HOME/webapps \
 && rm -rf $HGDB_HOME/classes \
 && cp -rf $HGDB_HOME/docker-init-config/classes $HGDB_HOME/classes \
 && groupadd -g 1000 mercury && useradd -u 1000 -g mercury -m -d $HGDB_HOME mercury \
 && chown -R mercury:mercury $HGDB_HOME \
 && chown -h mercury:mercury $HGDB_HOME

USER mercury
VOLUME ["/opt/mercury-3.0/lucene", "/opt/mercury-3.0/upload","/opt/mercury-3.0/poi-data"]
EXPOSE 8080 4000 1099
CMD ["/bin/sh", "-c", "bin/mercury-server.sh startInContainer"]