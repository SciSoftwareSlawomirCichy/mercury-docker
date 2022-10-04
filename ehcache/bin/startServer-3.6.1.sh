#!/bin/bash
#set -x
cd $EHCACHE_SERVER_HOME
echo "**************************"
echo "* Starting Ehcache Server $HGDB_NODE for $HGDB_NODES nodes of Mercury (HgDB) Cluster..."
echo "**************************"
bin/start-tc-server.sh -f $EHCACHE_SERVER_HOME/conf/$HGDB_NODES/$HGDB_NODE-config.xml
exit 0