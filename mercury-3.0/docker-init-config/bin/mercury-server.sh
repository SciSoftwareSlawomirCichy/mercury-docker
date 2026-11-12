#!/bin/bash
# Script to start and stop the Mercury services server.
# The script disables access to ports at startup, therefore an appropriate firewall configuration is required
# and giving mercury permission to do sudo (no password) operations on the file
# $MERCURY_HOME/bin/mercury-ports.sh which can only be run by a privileged user.

export MERCURY_HOME=$HGDB_HOME
export TOMCAT_BIN_DIR=$TOMCAT_HOME/bin
export DOKER_INIT_HOME=$HGDB_HOME/docker-init-config
STATUS="OK"
cd $TOMCAT_BIN_DIR

init()
{
	POSTGRESQL_CODED_PWD=`$HGDB_HOME/bin/mercury-cmd.sh -ep ${POSTGRESQL_PASSWD} | awk '!/Starting|Hello|Operation|Please/'`

	echo "Init commandLine.properties..."
	COMMAND_LINE_PROPS=$MERCURY_HOME/config/commandLine.properties
	cp -f $DOKER_INIT_HOME/config/commandLine.properties $COMMAND_LINE_PROPS 
	sed -i "s|POSTGRESQL_CONNECTION|${POSTGRESQL_CONNECTION}|g" $COMMAND_LINE_PROPS
	sed -i "s|POSTGRESQL_USER|${POSTGRESQL_USER}|g" $COMMAND_LINE_PROPS
	sed -i "s|POSTGRESQL_CODED_PWD|${POSTGRESQL_CODED_PWD}|g" $COMMAND_LINE_PROPS
	sed -i "s|ACTIVEMQ_TCP_CONNECTION|${ACTIVEMQ_TCP_CONNECTION}|g" $COMMAND_LINE_PROPS
	sed -i "s|SECURITY_TOKEN|${SECURITY_TOKEN}|g" $COMMAND_LINE_PROPS

	echo "Init ehcache.properties..."
	PROPS_FILE=$MERCURY_HOME/config/ehcache.properties
	cp -f $DOKER_INIT_HOME/config/ehcache.properties $PROPS_FILE 
	
	echo "Init ehcacheCommon.xml..."
	ECHACHE_FILE=$MERCURY_HOME/config/ehcacheCommon.xml
	cp -f $DOKER_INIT_HOME/config/ehcacheCommon.xml $ECHACHE_FILE 
	sed -i "s|EHCACHE_TERRACOTA_CONNECTION|${EHCACHE_TERRACOTA_CONNECTION}|g" $ECHACHE_FILE

	echo "Init ehcacheDefault.xml..."
	ECHACHE_FILE=$MERCURY_HOME/config/ehcacheDefault.xml
	cp -f $DOKER_INIT_HOME/config/ehcacheDefault.xml $ECHACHE_FILE 
	sed -i "s|EHCACHE_TERRACOTA_CONNECTION|${EHCACHE_TERRACOTA_CONNECTION}|g" $ECHACHE_FILE

	echo "Init lucene.properties..."
	PROPS_FILE=$MERCURY_HOME/config/lucene.properties
	cp -f $DOKER_INIT_HOME/config/lucene.properties $PROPS_FILE 

	echo "Init mercury.properties..."
	MERCURY_PROPS=$MERCURY_HOME/config/mercury.properties
	cp -f $DOKER_INIT_HOME/config/mercury.properties $MERCURY_PROPS 
	sed -i "s|HGDB_VERSION|${HGDB_VERSION}|g" $MERCURY_PROPS
	sed -i "s|HGDB_ROLE|${HGDB_ROLE}|g" $MERCURY_PROPS
	sed -i "s|HGDB_NODE|${HGDB_NODE}|g" $MERCURY_PROPS
	sed -i "s|HGDB_IS_CLUSTER|${HGDB_IS_CLUSTER}|g" $MERCURY_PROPS
	sed -i "s|HOST_NAME|${HOST_NAME}|g" $MERCURY_PROPS
	sed -i "s|HGDB_HA_GROUP|${HGDB_HA_GROUP}|g" $MERCURY_PROPS
	sed -i "s|POI_SERVER_NAME|${POI_SERVER_NAME}|g" $MERCURY_PROPS
	HGDB_WEB_URL="${HGDB_URL_SCHEMA}://${HGDB_URL_HOST}:${HGDB_URL_PORT}"
	sed -i "s|HGDB_WEB_URL|${HGDB_WEB_URL}|g" $MERCURY_PROPS
	sed -i "s|SECURITY_TOKEN|${SECURITY_TOKEN}|g" $MERCURY_PROPS

	# Uwierzytelnianie CMIS (Basic): klient OAuth, w którego realmie sprawdzane są nazwa i hasło. Bez obu zmiennych Basic
	# w CMIS zostaje wyłączone (szablon ma te wpisy w komentarzu); token Bearer działa zawsze.
	if [ -n "${CMIS_OAUTH_CLIENT_ID:-}" ] && [ -n "${CMIS_OAUTH_CLIENT_SECRET:-}" ]; then
		echo "Init CMIS OAuth client (${CMIS_OAUTH_CLIENT_ID})..."
		# znaki specjalne sed (&, |, \) w wartościach trzeba poprzedzić ukośnikiem
		cmis_esc() { printf '%s' "$1" | sed 's/[&|\\]/\\&/g'; }
		sed -i "s|^#\?mercury.cmis.security.oauthClientId=.*|mercury.cmis.security.oauthClientId=$(cmis_esc "$CMIS_OAUTH_CLIENT_ID")|" $MERCURY_PROPS
		sed -i "s|^#\?mercury.cmis.security.oauthClientSecret=.*|mercury.cmis.security.oauthClientSecret=$(cmis_esc "$CMIS_OAUTH_CLIENT_SECRET")|" $MERCURY_PROPS
	fi

	echo "Init context.xml..."
	CONTEXT_FILE=$TOMCAT_HOME/conf/context.xml
	cp -f $TOMCAT_HOME/conf/context.xml.docker-init $CONTEXT_FILE 
	sed -i "s|POSTGRESQL_CONNECTION|${POSTGRESQL_CONNECTION}|g" $CONTEXT_FILE
	sed -i "s|POSTGRESQL_USER|${POSTGRESQL_USER}|g" $CONTEXT_FILE
	sed -i "s|POSTGRESQL_PASSWD|${POSTGRESQL_PASSWD}|g" $CONTEXT_FILE
	# limity pul JDBC (maxTotal); suma pul wszystkich węzłów nie powinna przekraczać max_connections bazy
	for pool_var in POSTGRESQL_POOL_MAX_TOTAL POSTGRESQL_POOL_COMMON_MAX_TOTAL POSTGRESQL_POOL_LDAP_MAX_TOTAL; do
		pool_val="${!pool_var:-}"
		case "$pool_val" in
			''|0|*[!0-9]*) echo "ERROR: $pool_var must be a positive integer, got '$pool_val'"; exit 1 ;;
		esac
		sed -i "s|$pool_var|$pool_val|g" $CONTEXT_FILE
	done
	sed -i "s|ACTIVEMQ_TCP_CONNECTION|${ACTIVEMQ_TCP_CONNECTION}|g" $CONTEXT_FILE
	
	echo "Init server.xml..."
	LDAP_CONNECTION_CODED_PASSWD=`$HGDB_HOME/bin/mercury-cmd.sh -ep ${LDAP_CONNECTION_PASSWD} | awk '!/Starting|Hello|Operation|Please/'`
	SERVER_FILE=$TOMCAT_HOME/conf/server.xml
	cp -f $TOMCAT_HOME/conf/server.xml.docker-init $SERVER_FILE 
	sed -i "s|LDAP_CONNECTION_NAME|${LDAP_CONNECTION_NAME}|g" $SERVER_FILE
	sed -i "s|LDAP_CONNECTION_PASSWD|${LDAP_CONNECTION_CODED_PASSWD}|g" $SERVER_FILE
	sed -i "s|LDAP_CONNECTION|${LDAP_CONNECTION}|g" $SERVER_FILE
	sed -i "s|LDAP_USERS_DN|${LDAP_USERS_DN}|g" $SERVER_FILE
	sed -i "s|LDAP_ROLES_DN|${LDAP_ROLES_DN}|g" $SERVER_FILE
	sed -i "s|HGDB_URL_SCHEMA|${HGDB_URL_SCHEMA}|g" $SERVER_FILE
	sed -i "s|HGDB_URL_HOST|${HGDB_URL_HOST}|g" $SERVER_FILE
	sed -i "s|HGDB_URL_PORT|${HGDB_URL_PORT}|g" $SERVER_FILE
	echo "Initialized" > $TOMCAT_HOME/logs/catalina.out
}

initLucene() 
{
	DIR=$MERCURY_HOME/lucene
	# Indeks uznajemy za zainicjowany, gdy katalog index/Case ma zawartość (po udanym -gl jest tam co najmniej plik segments_N).
	# Samo niepuste lucene nie wystarcza: tworzą w nim pliki także inne elementy (np. LicenseKey.txt), a nieudane
	# pierwsze uruchomienie (np. awaria mercury-cmd) zostawiałoby puste katalogi i indeks nigdy nie powstałby.
	if [ -d "$DIR/index/Case" ] && [ "$(ls -A $DIR/index/Case)" ]; then
		echo "Lucene index initialized."
	else
	    echo "Lucene index initialization START"
	    mkdir -p $MERCURY_HOME/lucene/index/Case
	    mkdir -p $MERCURY_HOME/lucene/index2/Case
	    mkdir -p $MERCURY_HOME/lucene/backup
	    $MERCURY_HOME/bin/mercury-cmd.sh -gl Case
	    echo "Lucene index initialization END"
	fi
}

start()
{
	TIMEOUT="100"
	# Disabling access to Mercury services
	# Ports are disabled until the service server is completely awake
	#echo "Disable allowed ports..."
	#sudo $MERCURY_HOME/bin/mercury-ports.sh disable
	# Startuję serwer
	echo "Startup Apache Tomcat Server..."
	./startup.sh
	echo "Waiting for startup..."
	sleep 5
	USCOUNTER=$(expr $USCOUNTER + 1)
	while : ; do
	 X=`tail -20 ${TOMCAT_HOME}/logs/catalina.out | grep org.apache.catalina.startup.Catalina.start | awk '{print $7 }'`
	 PROGRESS="#$X"
	 if [ "#startup" = "$PROGRESS" ]; then
	   echo " done"
	   echo -ne '\007'
	   break
	 else
	   echo -en "$PROGRESS"
	   USCOUNTER=$(expr $USCOUNTER + 1)
	   if [ "$TIMEOUT" = "$USCOUNTER" ]; then
		  echo " timeout!"
		  STATUS="BAD"
		  break
	   else
		  sleep 3
	   fi
	 fi
	done
	# Enabling access to Mercury service ports
	#echo "Enable allowed ports..."
	#sudo $MERCURY_HOME/bin/mercury-ports.sh enable
}

stop()
{
	TIMEOUT="66"	
	echo "Shutdown Apache Tomcat Server..."
	./shutdown.sh
	echo "Waiting for shutdown..."
	UDCOUNTER=$(expr $UDCOUNTER + 1)
	while : ; do
	 X=`tail -20 ${TOMCAT_HOME}/logs/catalina.out | grep 'org.apache.coyote.AbstractProtocol.destroy Destroying ProtocolHandler \["http-nio' | awk '{print $7 }'`
	 PROGRESS="#$X"
	 if [ "#ProtocolHandler" = "$PROGRESS" ]; then
	   echo " done"
	   break
	 else
	   echo -en "$PROGRESS"
	   UDCOUNTER=$(expr $UDCOUNTER + 1)
	   if [ "$TIMEOUT" = "$UDCOUNTER" ]; then
		  echo " timeout!"
		  STATUS="BAD"
		  break
	   else
		  sleep 5
	   fi
	 fi
	done
}

startInContainer()
{
	init
	initLucene
	start
	$MERCURY_HOME/bin/process.sh
}

case "$1" in
	start)
		start
		;;
	startInContainer)
		startInContainer
		;;
	stop)
		stop
		;;
	restart)
		stop
		if [ "BAD" = "$STATUS" ]; then
			exit 1
		fi
		start
		;;
	*)
		echo "Usage: $0 {start|stop|restart}"
esac

#Trap SIGTERM
trap 'cleanup' SIGTERM

if [ "OK" = "$STATUS" ]; then
  exit 0
else
  exit 1
fi

