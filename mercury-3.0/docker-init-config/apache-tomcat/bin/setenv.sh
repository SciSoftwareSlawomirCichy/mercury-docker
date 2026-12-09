echo "**************************"
echo "* JAVA_HOME=$JAVA_HOME"
echo "* HOST_NAME=$HOST_NAME"
echo "* TOMCAT_HOME=$TOMCAT_HOME"
echo "**************************"

# Plik z PID-em Tomcata: catalina.sh zapisuje go przy starcie i usuwa przy zatrzymaniu (stop). Po awarii (np. zabicie JVM przez
# OOM-killera) plik zostaje z martwym PID-em, co wykrywa bin/process.sh i kończy kontener, żeby polityka restartu (Docker
# `restart`, Kubernetes) uruchomiła go ponownie. Bez tego PID 1 (tail) utrzymywał żywy kontener bez serwera.
export CATALINA_PID="${TOMCAT_HOME}/temp/tomcat.pid"

export JAVA_OPTS="$JAVA_OPTS\
 -Djavax.management.builder.initial=\
 -Dhttp.socket.timeout=600000\
 -server\
"

# -XX:ParallelCMSThreads=3\
# -Dcom.sun.management.jmxremote.authenticate=true\
# -Dcom.sun.management.jmxremote.password.file=${TOMCAT_HOME}/conf/jmxremote.password\
# -Dcom.sun.management.jmxremote.port=5001
# -javaagent:/opt/mercury-3.0/appagent/javaagent.jar

# Zrzut sterty po OutOfMemoryError (zadanie 268, obserwacja 257). Kontener po restarcie (liveness) traci zapisywalną warstwę,
# więc zrzut idzie na wolumen upload (wspólny), do katalogu węzła; bez wolumenu (compose) - do logs. Zrzut waży do -Xmx (4 GB).
HEAP_DUMP_DIR="${HEAP_DUMP_DIR:-/opt/mercury-3.0/upload/heapdumps/$(hostname)}"
mkdir -p "${HEAP_DUMP_DIR}" 2>/dev/null || HEAP_DUMP_DIR="${TOMCAT_HOME}/logs"
export HEAP_DUMP_DIR

export CATALINA_OPTS="-Xms1536m -Xmx4098m\
 -XX:-DisableExplicitGC\
 -XX:+OptimizeStringConcat\
 -XX:+UseG1GC\
 -XX:-UseGCOverheadLimit\
 -Xlog:gc*:file=${TOMCAT_HOME}/logs/loggc.log:time,uptime:filecount=10,filesize=10m\
 -Djava.locale.providers=COMPAT\
 -XX:HeapDumpPath=${HEAP_DUMP_DIR} -XX:+HeapDumpOnOutOfMemoryError\
 -XX:+ExitOnOutOfMemoryError\
 -Dsun.rmi.dgc.client.gcInterval=1200000 -Dsun.rmi.dgc.server.gcInterval=1200000\
 -Djaxws.share.dynamic.ports.enable=true\
 -Dfile.encoding=UTF-8\
 -Dclient.encoding.override=UTF-8\
 -Dcom.sun.management.jmxremote.port=5001\
 -Dcom.sun.management.jmxremote.ssl=false\
 -Dcom.sun.management.jmxremote.authenticate=false\
 -Dcom.sun.management.jmxremote\
 -Dcom.sun.management.jmxremote.local.only=false\
 -Djava.rmi.server.hostname=${HOST_NAME}\
 -Djavax.xml.bind.context.factory=org.eclipse.persistence.jaxb.JAXBContextFactory\
 -Dmercury.lucene.config.file=${HGDB_HOME}/config/lucene.properties\
 -Dmercury.config.file=${HGDB_HOME}/config/mercury.properties\
 -Dsclogger.config.file=${HGDB_HOME}/config/sclogger.properties\
 -Dlogback.configurationFile=file://${TOMCAT_HOME}/lib/logback.xml\
 -Dorg.jboss.logging.provider=slf4j\
"
# -Djavax.xml.bind.context.factory=org.eclipse.persistence.jaxb.JAXBContextFactory\
# -Djavax.xml.bind.context.factory=com.sun.xml.internal.bind.v2.ContextFactory\
