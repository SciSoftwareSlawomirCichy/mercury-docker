#!/bin/bash
#set -x

# Ścieżki do JAVA
export MERCURY_HOME=/opt/mercury-3.0
export JAVA_CMD=$JAVA_HOME/bin/java
# Ustawienia mazaznynu certyfikatów zaufanych
export TRUST_STORE=$JAVA_HOME/jre/lib/security/cacerts
export TRUST_STORE_TYPE=JKS
export TRUST_STORE_PASSWD=changeit

# Opcje JAVA
export JAVA_OPTS="-Xmx512m -Xms512m -Xmn90m\
 -Dsclogger.config.file=../config/sclogger.properties
 -Djavax.management.builder.initial=\
 -Dhttp.socket.timeout=600000\
 -Dclient.encoding.override=UTF-8\
 -Dfile.encoding=UTF-8\
 -Djavax.net.ssl.trustStore=$TRUST_STORE\
 -Djavax.net.ssl.trustStoreType=$TRUST_STORE_TYPE\
 -Djavax.net.ssl.trustStorePassword=$TRUST_STORE_PASSWD\
 -Dmercury.lucene.config.file=$MERCURY_HOME/config/lucene.properties
"
# Ustawienie classpath dla narzędzia.
# Uwaga! na separatory ścieżek:
#   - Windows: ";" (łącznie z cygwin)
#   - Unix: ":"
MERCURY_CLASSPATH="../libExt/*\
:../lib/*\
:../jdbcdrivers/*\
:../config/\
:../classes/\
:$CLASSPATH\
"
cd $MERCURY_HOME/bin
echo "Starting Mercury Tool..."

$JAVA_CMD $JAVA_OPTS -cp $MERCURY_CLASSPATH pro.ibpm.mercury.cmd.CommandLine $@
