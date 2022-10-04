/***************************************
* NODE 1 - Tomcat - START
***************************************/
[ bin]$ cd /opt/mercury-3.0
[ mercury-3.0]$ tar -xzvf ../mercury-3.0-install/apache-tomcat-8.5.37.tar.gz
[ mercury-3.0]$ cd /opt/mercury-3.0/apache-tomcat-8.5.37/bin

# skopiuj z instalki przykładowy plik setenv.sh
----------------------
export MERCURY_ROOT=/opt/mercury-3.0
export JAVA_HOME="$MERCURY_ROOT/java"
export TOMCAT_HOME="$MERCURY_ROOT/apache-tomcat-8.5.37"
export HOST_NAME=mercury-ap.local.umed.pl

# -Dcom.sun.management.jmxremote.authenticate=true\
# -Dcom.sun.management.jmxremote.password.file=$TOMCAT_HOME/conf/jmxremote.password\
# -Dcom.sun.management.jmxremote.port=5001\
export CATALINA_OPTS="-Xms1536m -Xmx4098m\
 -XX:-DisableExplicitGC\
 -XX:+OptimizeStringConcat\
 -Xloggc:$TOMCAT_HOME/logs/loggc.log -XX:-UseGCLogFileRotation -XX:NumberOfGCLogFiles=10 -XX:GCLogFileSize=10m\
 -XX:HeapDumpPath=$TOMCAT_HOME/logs -XX:-HeapDumpOnOutOfMemoryError\
 -Dsun.rmi.dgc.client.gcInterval=1200000 -Dsun.rmi.dgc.server.gcInterval=1200000\
 -Djaxws.share.dynamic.ports.enable=true\
 -Dfile.encoding=UTF-8\
 -Dclient.encoding.override=UTF-8\
 -Dcom.sun.management.jmxremote.ssl=false\
 -Dcom.sun.management.jmxremote.authenticate=false\
 -Dcom.sun.management.jmxremote\
 -Djava.rmi.server.hostname=$HOST_NAME\
"

echo "CATALINA_OPTS=$CATALINA_OPTS"
----------------------
[ mercury-3.0]$ chmod u+x setenv.sh

# 2. konfiguracja źródeł danych
vim ../conf/context.xml
----------------------
       <!-- podstawowe źródło danych -->
        <Resource name="jdbc/MercuryDB"
			global="jdbc/MercuryDB" auth="Container"
			type="javax.sql.DataSource"
			driverClassName="org.postgresql.Driver"
			url="jdbc:postgresql://mercury-db.local.umed.pl:5432/mercury-db"
			username="mercury"
			password="mrc3001.2020"
			maxTotal="160"
			maxIdle="100"
			minIdle="30"
			maxWaitMillis="1200000"
			removeAbandonedOnBorrow="true"
			removeAbandonedTimeout="60"
			logAbandoned="true"
			testOnBorrow="true"
			validationQuery="select version()"/>

        <Resource name="jdbc/MercuryDBCommon"
			global="jdbc/MercuryDBCommon" auth="Container"
			type="javax.sql.DataSource"
			driverClassName="org.postgresql.Driver"
			url="jdbc:postgresql://mercury-db.local.umed.pl:5432/mercury-common"
			username="mercury"
			password="mrc3001.2020"
			maxTotal="50"
			maxIdle="5"
			maxWaitMillis="100000"
			removeAbandonedOnBorrow="true"
			removeAbandonedTimeout="60"
			logAbandoned="true"
			testOnBorrow="true"
			validationQuery="select version()"/>

        <Resource name="jdbc/MercuryLdapDBPoSql"
			global="jdbc/MercuryLdapDBPoSql" auth="Container"
			type="javax.sql.DataSource"
			driverClassName="org.postgresql.Driver"
			url="jdbc:postgresql://mercury-db.local.umed.pl:5432/mercury-ldap"
			username="mercury"
			password="mrc3001.2020"
			maxTotal="20"
			maxIdle="10"
			maxWaitMillis="-1"
			removeAbandonedOnBorrow="true"
			removeAbandonedTimeout="60"
			logAbandoned="true"
			testOnBorrow="true"
			validationQuery="select version()"/>

        <!-- źródło danych dla kolejki ActiveMQ -->
        <Resource name="jms/ConnectionFactory" auth="Container" type="org.apache.activemq.ActiveMQConnectionFactory" description="JMS Connection Factory"
                factory="org.apache.activemq.jndi.JNDIReferenceFactory" brokerURL="tcp://localhost:61616" brokerName="LocalActiveMQBroker"/>


----------------------

# 3. konfiguracja serwera + mechanizmy uwierzytelniania (konfiguracja na podstawie skonfigurowanego LDAP'a)
/******************
CN=BPM secservice,OU=IBM,OU=Firmy,DC=tst,DC=local  Phienu7aishahwo
ldap://01SRVAD10.tst.local:389
DC=tst,DC=local
<baseFilter>(sAMAccountName={0})</baseFilter>
<rolesCtxDN>DC=tst,DC=local</rolesCtxDN>
<roleFilter>(&amp;(objectClass=group)(flags=1)(member={1}))</roleFilter>
******************/
PROBLEM!!!
[mercury@mercury-ap bin]$ telnet 01SRVAD10.tst.local 389
Trying 192.168.15.205...

vim conf/server.xml
 --------------
 <!-- ............ --->
 <Realm className="org.apache.catalina.realm.LockOutRealm">
	<!-- This Realm uses the UserDatabase configured in the global JNDI resources 
		under the key "UserDatabase". Any edits that are performed against this UserDatabase 
		are immediately available for use by the Realm. -->
	<Realm className="pro.ibpm.mercury.gui.core.auth.TomcatLdapRealm"
		connectionURL="ldap://172.16.201.101:389"
		userBase="DC=local,DC=umed,DC=pl" userSearch="(sAMAccountName={0})"
		userSubtree="true" roleBase="OU=UMED,DC=local,DC=umed,DC=pl" roleName="cn"
		roleSearch="(&amp;(objectClass=group)(flags=1)(member={1}))"
		roleSubtree="true" dsJndiName="jdbc/MercuryLdapDBPoSql" debug="9" />
 </Realm>
 <!-- ............ --->
 <Host name="localhost" appBase="webapps" unpackWARs="true"
	autoDeploy="false">
 <!-- ............ --->
 --------------
 # 4. konfiguracja filrów CORS
 vim ../conf/web.xml
-----------
     <filter>
        <filter-name>CorsFilter</filter-name>
        <filter-class>org.apache.catalina.filters.CorsFilter</filter-class>
    </filter>
    <filter-mapping>
        <filter-name>CorsFilter</filter-name>
        <url-pattern>/*</url-pattern>
    </filter-mapping>
------------
