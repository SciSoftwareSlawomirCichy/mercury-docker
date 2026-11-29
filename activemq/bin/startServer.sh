#!/bin/bash
#set -x
cd /opt/$ACTIVEMQ

# Init Apache ActiveMQ configuration - START
cp conf/${HGDB_NODES}_activemq.xml conf/activemq.xml
sed -i "s|POSTGRESQL_SERVER_NAME|${POSTGRESQL_SERVER_NAME}|g" conf/activemq.xml
sed -i "s|HGDB_USER_PASSWORD|${HGDB_USER_PASSWORD}|g" conf/activemq.xml
# Users passwords (admin and user)
cp conf/jetty-realm.properties.init conf/jetty-realm.properties
sed -i "s|MQ_ADMIN_PASSWORD|${MQ_ADMIN_PASSWORD}|g" conf/jetty-realm.properties
sed -i "s|MQ_USER_PASSWORD|${MQ_USER_PASSWORD}|g" conf/jetty-realm.properties
# Init Apache ActiveMQ configuration - END

echo "**************************"
echo "* Starting ActiveMQ Server for $HGDB_NODES nodes of Mercury (HgDB) Cluster..."
echo "**************************"
# JDK 17: zwykły skrypt bin/activemq (sam ustawia --add-opens dla JDK 9+); wrapper Tanuki z bin/linux-x86-64 wymagałby JDK_JAVA_OPTIONS
# ACTIVEMQ_HOME z ENV Dockerfile to dowiązanie /opt/activemq; Jetty 9.4 odrzuca zasoby aplikacji WWW (konsola /admin) przez alias symlinku,
# więc skrypt bin/activemq dostaje rzeczywistą ścieżkę (stary wrapper Tanuki rozwiązywał ją sam)
export ACTIVEMQ_HOME=/opt/$ACTIVEMQ
export ACTIVEMQ_BASE=/opt/$ACTIVEMQ
export ACTIVEMQ_OPTS_MEMORY="-Xms1024m -Xmx1024m"
exec bin/activemq console
exit 0