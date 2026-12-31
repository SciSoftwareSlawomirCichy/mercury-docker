#!/bin/bash
#set -x
export LANG=pl_PL.UTF-8
export LC_ALL=pl_PL.UTF-8

JAVA_HOME=${JAVA_HOME:-/opt/java}
#export JAVA_HOME
JAVA_CMD=$JAVA_HOME/bin/java
export JAVA_CMD

STOP_PASSWORD=${POI_STOP_PASSWORD:-admin01}
# nazwa, pod którą serwer jest osiągalny dla klientów RMI (Mercury); stub RMI wskazuje ten adres, więc w sieci kontenerów
# (Docker, Kubernetes) musi to być nazwa usługi serwera POI (zmienna środowiskowa POI_HOST_NAME), a nie localhost
HOST_NAME=${POI_HOST_NAME:-localhost}
HOST_PORT=10090
APP_HOME=/opt/poi-server
APP_VERSION=${APP_VERSION:-${POI_SERVER_VERSION:-4.1.0.11}}
APP_LOGBACK_CONFIG_FILE=$APP_HOME/conf/logback.xml
export APP_HOME APP_LOGBACK_CONFIG_FILE HOST_NAME HOST_PORT
cd $APP_HOME/bin
# wersja serwera w konfiguracji węzła (excel.server.version): w plikach conf/nodeN.properties jest znacznik POI_SERVER_VERSION;
# podstawienie po nazwie klucza działa też przy kolejnym starcie kontenera (plik jest już zmieniony)
sed -i "s|^excel.server.version=.*|excel.server.version=${APP_VERSION}|" $APP_HOME/conf/$HGDB_NODE.properties
# Source function library.
#. /etc/init.d/functions

DIR=$APP_HOME/data
if [ "$(ls -A $DIR)" ]; then
	echo "Take action $DIR is not Empty"
else
    echo "$DIR is Empty"
    cp -r $APP_HOME/data-init/jasperreports $DIR/jasperreports
    cp -r $APP_HOME/data-init/jaspertemplates $DIR/jaspertemplates
    cp $APP_HOME/data-init/*.xlsx $DIR
fi

startOnConsole() {
		echo "**************************"
        echo "* Starting Excel server for $HGDB_NODE of Mercury (HgDB)..."
		echo "**************************"
		# exec: JVM przejmuje PID 1 i obsluguje SIGTERM (bez exec powloka ignorowala sygnal i kubelet konczyl pod przez SIGKILL)
		exec $JAVA_CMD -Dexcel.server.config.file=$APP_HOME/conf/$HGDB_NODE.properties -Dfile.encoding=UTF-8 -Djava.rmi.useLocalHostName=true -Djava.rmi.server.hostname=$HOST_NAME -Djava.rmi.server.codebase=file:../lib/poi-toolkit-$APP_VERSION.jar -Dlogback.configurationFile=file:///$APP_LOGBACK_CONFIG_FILE -classpath "../lib/*;../conf/*" -jar ../lib/poi-toolkit-$APP_VERSION.jar
        disown -h
}


start() {
		echo "**************************"
        echo "* Starting Excel server for $HGDB_NODE of Mercury (HgDB)..."
		echo "**************************"
		$JAVA_CMD -Dexcel.server.config.file=$APP_HOME/conf/$HGDB_NODE.properties -Dfile.encoding=UTF-8 -Djava.rmi.useLocalHostName=true -Djava.rmi.server.hostname=$HOST_NAME -Djava.rmi.server.codebase=file:../lib/poi-toolkit-$APP_VERSION.jar -Dlogback.configurationFile=file:///$APP_LOGBACK_CONFIG_FILE -classpath "../lib/*;../conf/*" -jar ../lib/poi-toolkit-$APP_VERSION.jar &> ../logs/start.log &
        disown -h
}

stop() {
		echo "**************************"
		echo "* Shutting Excel server..."
		echo "**************************"
		wget https://$HOST_NAME:$HOST_PORT/stop?passwd=$STOP_PASSWORD --no-check-certificate --secure-protocol=TLSv1
        rm -rf stop\?passwd\=$STOP_PASSWORD
}

case "$1" in
    startOnConsole)
        startOnConsole
        ;;
    start)
        start
        ;;
    stop)
        stop
        ;;
    restart)
        stop
        start
        ;;
    *)
        echo "Usage:  {startOnConsole|start|stop|restart}"
        exit 1
        ;;
esac
exit 0