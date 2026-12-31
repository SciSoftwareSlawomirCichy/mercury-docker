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
	if [ -z "${SECURITY_TOKEN:-}" ] || [ "${SECURITY_TOKEN}" = "CHANGE_ME" ]; then
		echo "ERROR: SECURITY_TOKEN (token klastra, mercury.ws.security.token) nie jest ustawiony. Wygeneruj go (bin/generate-security-token.sh) i ustaw taki sam w kazdym wezle." >&2
		exit 1
	fi

	POSTGRESQL_CODED_PWD=`$HGDB_HOME/bin/mercury-cmd.sh ep ${POSTGRESQL_PASSWD} | awk '!/Starting|Hello|Operation|Please/'`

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
	sed -i "s|HGDB_POI_SERVER_VERSION|${HGDB_POI_SERVER_VERSION}|g" $MERCURY_PROPS
	HGDB_WEB_URL="${HGDB_URL_SCHEMA}://${HGDB_URL_HOST}:${HGDB_URL_PORT}"
	sed -i "s|HGDB_WEB_URL|${HGDB_WEB_URL}|g" $MERCURY_PROPS
	sed -i "s|SECURITY_TOKEN|${SECURITY_TOKEN}|g" $MERCURY_PROPS

	# Uwierzytelnianie CMIS (Basic): klient OAuth, w którego realmie sprawdzane są nazwa i hasło. Bez obu zmiennych
	# obowiązuje klient domyślny z mercury.properties (GIUPortalClient); token Bearer działa zawsze.
	if [ -n "${CMIS_OAUTH_CLIENT_ID:-}" ] && [ -n "${CMIS_OAUTH_CLIENT_SECRET:-}" ]; then
		echo "Init CMIS OAuth client (${CMIS_OAUTH_CLIENT_ID})..."
		# znaki specjalne sed (&, |, \) w wartościach trzeba poprzedzić ukośnikiem
		cmis_esc() { printf '%s' "$1" | sed 's/[&|\\]/\\&/g'; }
		sed -i "s|^#\?mercury.cmis.security.oauthClientId=.*|mercury.cmis.security.oauthClientId=$(cmis_esc "$CMIS_OAUTH_CLIENT_ID")|" $MERCURY_PROPS
		sed -i "s|^#\?mercury.cmis.security.oauthClientSecret=.*|mercury.cmis.security.oauthClientSecret=$(cmis_esc "$CMIS_OAUTH_CLIENT_SECRET")|" $MERCURY_PROPS
	fi

	# Klient OAuth realmu dla uslug SOAP i zdalnych (weryfikacja kontekstu klientow z wlasnym tokenem, zadanie 260). Bez obu
	# zmiennych obowiazuje klient domyslny z mercury.properties (GIUPortalClient).
	if [ -n "${WS_OAUTH_CLIENT_ID:-}" ] && [ -n "${WS_OAUTH_CLIENT_SECRET:-}" ]; then
		echo "Init WS OAuth client (${WS_OAUTH_CLIENT_ID})..."
		ws_esc() { printf '%s' "$1" | sed 's/[&|\]/\&/g'; }
		sed -i "s|^#\?mercury.ws.security.oauthClientId=.*|mercury.ws.security.oauthClientId=$(ws_esc "$WS_OAUTH_CLIENT_ID")|" $MERCURY_PROPS
		sed -i "s|^#\?mercury.ws.security.oauthClientSecret=.*|mercury.ws.security.oauthClientSecret=$(ws_esc "$WS_OAUTH_CLIENT_SECRET")|" $MERCURY_PROPS
	fi

	# Dostęp REST narzędzia mercury-cmd (index-backup, index-restore, index-backups): adres tego węzła, adresy węzłów
	# klastra (kontenery i usługi mercury-node<N>, N = 1..HGDB_NODES) oraz klient OAuth z mercury.properties. Dzięki temu
	# z dowolnego węzła działa: mercury-cmd.sh ib --node node1 --user ... oraz ir --node node2 --backup-id ...
	echo "Init mercury-cmd REST access..."
	REST_PORT=8080
	sed -i "s|^#\?mercury.cmd.rest.url=.*|mercury.cmd.rest.url=http://localhost:${REST_PORT}/mercury-ws-app|" $COMMAND_LINE_PROPS
	if [ -n "${HGDB_NODE:-}" ]; then
		sed -i "s|^#\?mercury.cmd.rest.node=.*|mercury.cmd.rest.node=${HGDB_NODE}|" $COMMAND_LINE_PROPS
	fi
	case "${HGDB_NODES:-}" in
		''|*[!0-9]*) ;;
		*) if [ "${HGDB_NODES}" -gt 1 ]; then
			for n in $(seq 1 "${HGDB_NODES}"); do
				sed -i "/^mercury.cmd.rest.url.node${n}=/d;/^#mercury.cmd.rest.url.node${n}=/d" $COMMAND_LINE_PROPS
				echo "mercury.cmd.rest.url.node${n}=http://mercury-node${n}:${REST_PORT}/mercury-ws-app" >> $COMMAND_LINE_PROPS
			done
		fi ;;
	esac
	REST_CLIENT_ID=$(grep -E '^mercury.cmis.security.oauthClientId=' $MERCURY_PROPS | head -1 | cut -d= -f2-)
	REST_CLIENT_SECRET=$(grep -E '^mercury.cmis.security.oauthClientSecret=' $MERCURY_PROPS | head -1 | cut -d= -f2-)
	if [ -n "$REST_CLIENT_ID" ] && [ -n "$REST_CLIENT_SECRET" ]; then
		rest_esc() { printf '%s' "$1" | sed 's/[&|\]/\&/g'; }
		sed -i "s|^#\?mercury.cmd.rest.clientId=.*|mercury.cmd.rest.clientId=$(rest_esc "$REST_CLIENT_ID")|" $COMMAND_LINE_PROPS
		sed -i "s|^#\?mercury.cmd.rest.clientSecret=.*|mercury.cmd.rest.clientSecret=$(rest_esc "$REST_CLIENT_SECRET")|" $COMMAND_LINE_PROPS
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
	LDAP_CONNECTION_CODED_PASSWD=`$HGDB_HOME/bin/mercury-cmd.sh ep ${LDAP_CONNECTION_PASSWD} | awk '!/Starting|Hello|Operation|Please/'`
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
	initTomcatCluster
	initTomcatSsoValve
	echo "Initialized" > $TOMCAT_HOME/logs/catalina.out
}

# SingleSignOn (zadanie 96): wspólne uwierzytelnienie aplikacji z logowaniem FORM (mercury-ws-app, mercury-gui-registry,
# mercury-gui-auth). Przy włączonym Tomcat Cluster działa ClusterSingleSignOn (stan SSO jest replikowany między węzłami:
# logowanie i wylogowanie w jednej aplikacji działa w pozostałych, także na innym węźle), inaczej zwykły SingleSignOn.
# Valve rejestruje własny ClusterListener sam. Nie wpisywać ClusterSingleSignOnListener do server.xml (brak domyślnego
# konstruktora, Tomcat nie wystartuje).
initTomcatSsoValve()
{
	SSO_VALVE="org.apache.catalina.authenticator.SingleSignOn"
	if [ -n "${TOMCAT_CLUSTER_MEMBERS:-}" ]; then
		SSO_VALVE="org.apache.catalina.ha.authenticator.ClusterSingleSignOn"
	fi
	sed -i "s|<!-- TOMCAT_SSO_VALVE -->|<Valve className=\"${SSO_VALVE}\"/>|" $SERVER_FILE
	if ! grep -q "className=\"${SSO_VALVE}\"" $SERVER_FILE; then
		echo "ERROR: could not insert the SingleSignOn valve into $SERVER_FILE."
		exit 1
	fi
}

# Tomcat Cluster (zadanie 227): replikacja sesji HTTP, żeby logowanie FORM działało przy round-robin na load balancerze.
# Włączany zmienną TOMCAT_CLUSTER_MEMBERS (nazwy hostów wszystkich węzłów po przecinku, razem z tym węzłem, np.
# "mercury-node1,mercury-node2,mercury-node3"); HOST_NAME musi być jedną z nich. Puste = klaster wyłączony (jeden węzeł).
# Port replikacji: TOMCAT_CLUSTER_PORT (domyślnie 4000, między węzłami, nie publikować na hoście).
initTomcatCluster()
{
	DESCRIPTORS_DIR=$TOMCAT_HOME/conf/Catalina/localhost
	mkdir -p $DESCRIPTORS_DIR
	# deskryptory z poprzedniego startu (kontener może być restartowany z inną konfiguracją)
	rm -f $DESCRIPTORS_DIR/mercury-gui-registry.xml $DESCRIPTORS_DIR/mercury-gui-auth.xml $DESCRIPTORS_DIR/mercury-ws-app.xml
	if [ -z "${TOMCAT_CLUSTER_MEMBERS:-}" ]; then
		echo "Tomcat Cluster: disabled (TOMCAT_CLUSTER_MEMBERS is empty)."
		return 0
	fi
	echo "Init Tomcat Cluster (${TOMCAT_CLUSTER_MEMBERS})..."
	CLUSTER_PORT="${TOMCAT_CLUSTER_PORT:-4000}"
	case "$CLUSTER_PORT" in
		''|0|*[!0-9]*) echo "ERROR: TOMCAT_CLUSTER_PORT must be a positive integer, got '$CLUSTER_PORT'"; exit 1 ;;
	esac
	# Authenticator musi być w common.loader Tomcata (jar mercury-gui-core w $HGDB_HOME/lib). Gdyby go zabrakło, Tomcat nie
	# zgłosiłby błędu, tylko uruchomiłby aplikacje BEZ uwierzytelniania, więc przerywamy start.
	CORE_JAR=$(ls $HGDB_HOME/lib/mercury-gui-core-*.jar 2>/dev/null | head -1)
	if [ -z "$CORE_JAR" ] || ! unzip -l "$CORE_JAR" | grep -q "org/mercury/gui/auth/ClusterFormAuthenticator.class"; then
		echo "ERROR: ClusterFormAuthenticator not found in $HGDB_HOME/lib/mercury-gui-core-*.jar (requires mercury 3.0.4.24 or later)."
		exit 1
	fi
	LOCAL_ID=""
	OTHER_MEMBERS_FILE=$(mktemp)
	INDEX=0
	for member in $(echo "$TOMCAT_CLUSTER_MEMBERS" | tr ',' ' '); do
		INDEX=$(expr $INDEX + 1)
		case "$member" in
			*[!A-Za-z0-9._-]*) echo "ERROR: invalid host name '$member' in TOMCAT_CLUSTER_MEMBERS"; exit 1 ;;
		esac
		UNIQUE_ID=$(printf '{0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,%d}' $INDEX)
		if [ "$member" = "$HOST_NAME" ]; then
			LOCAL_ID="$UNIQUE_ID"
		else
			echo "          <Member className=\"org.apache.catalina.tribes.membership.StaticMember\" host=\"$member\" port=\"$CLUSTER_PORT\" uniqueId=\"$UNIQUE_ID\"/>" >> $OTHER_MEMBERS_FILE
		fi
	done
	if [ -z "$LOCAL_ID" ]; then
		echo "ERROR: HOST_NAME='$HOST_NAME' is not on the TOMCAT_CLUSTER_MEMBERS list ($TOMCAT_CLUSTER_MEMBERS)."
		exit 1
	fi
	CLUSTER_FILE=$(mktemp)
	cp -f $TOMCAT_HOME/conf/cluster.xml.docker-init $CLUSTER_FILE
	sed -i "s|TOMCAT_CLUSTER_LOCAL_ID|${LOCAL_ID}|g; s|TOMCAT_CLUSTER_PORT|${CLUSTER_PORT}|g" $CLUSTER_FILE
	sed -i -e "/TOMCAT_CLUSTER_OTHER_MEMBERS/{r $OTHER_MEMBERS_FILE" -e "d}" $CLUSTER_FILE
	sed -i "/<Engine name=\"Catalina\" defaultHost=\"localhost\">/r $CLUSTER_FILE" $SERVER_FILE
	rm -f $OTHER_MEMBERS_FILE $CLUSTER_FILE
	if [ "$(grep -c StaticMembershipService $SERVER_FILE)" != "1" ]; then
		echo "ERROR: could not insert the Cluster element into $SERVER_FILE."
		exit 1
	fi
	# aplikacje z logowaniem FORM: authenticator i strona startowa po zalogowaniu
	for app in "mercury-gui-registry|/registry/mercury-registry" "mercury-gui-auth|/ui/home" "mercury-ws-app|/"; do
		cp -f $TOMCAT_HOME/conf/context-form-cluster.xml.docker-init $DESCRIPTORS_DIR/${app%%|*}.xml
		sed -i "s|LANDING_PAGE|${app##*|}|g" $DESCRIPTORS_DIR/${app%%|*}.xml
	done
}

initLucene() 
{
	DIR=$MERCURY_HOME/lucene
	# Indeks uznajemy za zainicjowany, gdy katalog index/Case ma zawartość (po udanym gl jest tam co najmniej plik segments_N).
	# Samo niepuste lucene nie wystarcza: tworzą w nim pliki także inne elementy (np. LicenseKey.txt), a nieudane
	# pierwsze uruchomienie (np. awaria mercury-cmd) zostawiałoby puste katalogi i indeks nigdy nie powstałby.
	if [ -d "$DIR/index/Case" ] && [ "$(ls -A $DIR/index/Case)" ]; then
		echo "Lucene index initialized."
	else
	    echo "Lucene index initialization START"
	    mkdir -p $MERCURY_HOME/lucene/index/Case
	    mkdir -p $MERCURY_HOME/lucene/index2/Case
	    mkdir -p $MERCURY_HOME/lucene/backup
	    # --skip-without-schema: na świeżej bazie schemat tworzy dopiero serwer (start Tomcata), więc wtedy pomijam gl bez błędu
	    $MERCURY_HOME/bin/mercury-cmd.sh gl --skip-without-schema Case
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
	# liczba obrotów pętli po 5 s; cleanup() (zamknięcie kontenera) ustawia mniej, by zmieścić się w terminationGracePeriodSeconds
	TIMEOUT="${STOP_TIMEOUT:-66}"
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

# Zamknięcie kontenera (SIGTERM od Dockera/Kubernetesa, zadanie 278): PID 1 bez własnego trap ignoruje SIGTERM, więc
# bez tego Tomcat nie był zatrzymywany (shutdown.sh), a po terminationGracePeriodSeconds kończył go SIGKILL.
# Czas czekania na zamknięcie Tomcata (obroty po 5 s) musi się zmieścić w terminationGracePeriodSeconds poda
# (domyślnie 120 s w chartach i kompozycjach; 22 obroty to ok. 110 s).
cleanup()
{
	trap '' SIGTERM
	echo "SIGTERM: zamykam serwer Mercury..."
	if [ -f "${CATALINA_PID:-$TOMCAT_HOME/temp/tomcat.pid}" ]; then
		STOP_TIMEOUT="${STOP_TIMEOUT:-22}"
		stop
	fi
	if [ -n "$PROCESS_PID" ]; then
		kill "$PROCESS_PID" 2>/dev/null
	fi
	exit 0
}

startInContainer()
{
	init
	initLucene
	start
	# process.sh w tle i wait: trap w bashu uruchamia się dopiero po zakończeniu polecenia pierwszoplanowego,
	# a wait jest przerywane sygnałem, dla którego ustawiono trap
	$MERCURY_HOME/bin/process.sh &
	PROCESS_PID=$!
	wait $PROCESS_PID
}

# trap musi być ustawiony przed case: startInContainer blokuje do końca życia kontenera
trap 'cleanup' SIGTERM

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

if [ "OK" = "$STATUS" ]; then
  exit 0
else
  exit 1
fi

