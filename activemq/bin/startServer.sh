#!/bin/bash
#set -x
cd /opt/$ACTIVEMQ
cp conf/${HGDB_NODES}_activemq.xml conf/activemq.xml
echo "**************************"
echo "* Starting ActiveMQ Server for $HGDB_NODES nodes of Mercury (HgDB) Cluster..."
echo "**************************"
bin/linux-x86-64/activemq console
exit 0