FROM centos:8
ENV container=docker
RUN (cd /lib/systemd/system/sysinit.target.wants/; for i in *; do [ $i == \
systemd-tmpfiles-setup.service ] || rm -f $i; done); \
rm -f /lib/systemd/system/multi-user.target.wants/*;\
rm -f /etc/systemd/system/*.wants/*;\
rm -f /lib/systemd/system/local-fs.target.wants/*; \
rm -f /lib/systemd/system/sockets.target.wants/*udev*; \
rm -f /lib/systemd/system/sockets.target.wants/*initctl*; \
rm -f /lib/systemd/system/basic.target.wants/*;\
rm -f /lib/systemd/system/anaconda.target.wants/*;

RUN cd /etc/yum.repos.d/ \
 && sed -i 's/mirrorlist/#mirrorlist/g' /etc/yum.repos.d/CentOS-* \
 && sed -i 's|#baseurl=http://mirror.centos.org|baseurl=http://vault.centos.org|g' /etc/yum.repos.d/CentOS-* \
 && dnf install unzip sudo net-tools -y

ENV LANG=pl_PL.UTF-8

# Default name of Mercury (HGDB) node
# Variable can use values:
# node1 - one node called "node1"
# node2 - one node called "node2"
# node3 - one node called "node3"
ENV HGDB_NODE=node1
ENV HOST_NAME=mercury-node1
ENV HGDB_HOME=/opt/mercury-3.0
ENV HGDB_VERSION=3.0.3.2.11.POSTGRESQL.20221006
ENV HGDB_IS_CLUSTER=false
ENV HGDB_ROLE=MASTER
ENV HGDB_HA_GROUP=hgdbsample
ENV HGDB_URL_SCHEMA=http
ENV HGDB_URL_HOST=mercury-node1
ENV HGDB_URL_PORT=8080

ENV POI_SERVER_NAME=poi-server-node1
ENV TOMCAT_HOME=/opt/mercury-3.0/apache-tomcat
ENV TOMCAT_VERSION=8.5.82
ENV JAVA_HOME=/opt/mercury-3.0/java
ENV JAVA_VERSION=1.8.0_202
ENV JAVA_PACKAGE=jdk-8u202-linux-x64.tar.gz
ENV LDAP_CONNECTION="ldap://openldap:389"
ENV LDAP_USERS_DN="ou=People,dc=scisoftware,dc=pl"
ENV LDAP_ROLES_DN="ou=Groups,dc=scisoftware,dc=pl"
ENV LDAP_CONNECTION_NAME="cn=FrontendAccount,ou=technical,dc=scisoftware,dc=pl"
ENV LDAP_CONNECTION_PASSWD="secret"
ENV POSTGRESQL_CONNECTION="postgres-db:5432"
ENV POSTGRESQL_USER="mercury"
ENV POSTGRESQL_PASSWD="secret"
ENV ACTIVEMQ_TCP_CONNECTION="activemq:61616"
ENV SECURITY_TOKEN="3e6769457de88565bfdeb3ba3765bec2"
ENV EHCACHE_TERRACOTA_CONNECTION="ehcache-node1:9410/clustered"
ARG PACKAGES_URL=http://nexus.bojano.local:8081/repository/mercury-docker-packages

RUN mkdir -p $HGDB_HOME/poi-data \
 && curl $PACKAGES_URL/apache-tomcat-${TOMCAT_VERSION}.tar.gz -o $HGDB_HOME/apache-tomcat-${TOMCAT_VERSION}.tar.gz \
 && curl $PACKAGES_URL/$JAVA_PACKAGE -o $HGDB_HOME/$JAVA_PACKAGE \
 && curl $PACKAGES_URL/mercury-install-package-${HGDB_VERSION}.zip -o $HGDB_HOME/mercury-install-package-${HGDB_VERSION}.zip
ADD docker-init-config $HGDB_HOME/docker-init-config

WORKDIR $HGDB_HOME
RUN tar xzf jdk-8u202-linux-x64.tar.gz \
 && mv jdk${JAVA_VERSION} java \
 && tar xzf apache-tomcat-${TOMCAT_VERSION}.tar.gz \
 && mv apache-tomcat-${TOMCAT_VERSION} apache-tomcat \
 && unzip mercury-install-package-${HGDB_VERSION}.zip \
 && mkdir -p JNDI-Directory/jdbc \
 && mkdir -p JNDI-Directory/jms

RUN cp -f $HGDB_HOME/docker-init-config/bin/* $HGDB_HOME/bin \
 && chmod 555 $HGDB_HOME/bin/* \
 && cp $HGDB_HOME/lib20/* $HGDB_HOME/lib \
 && rm -rf $HGDB_HOME/lib/mercury-ws-server-api-*.jar \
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
 && groupadd mercury && useradd -g mercury -m -d $HGDB_HOME mercury \
 && chown -R mercury:mercury $HGDB_HOME \
 && chown -h mercury:mercury $HGDB_HOME

USER mercury
VOLUME ["/opt/mercury-3.0/lucene", "/opt/mercury-3.0/upload","/opt/mercury-3.0/poi-data"]
EXPOSE 8080
CMD ["/bin/sh", "-c", "bin/mercury-server.sh startInContainer"]