/***************************************
* NODE 1 - ActiveMQ - START
***************************************/
[root@server]# su - mercury
[ ~]$ cd /opt/mercury-3.0
[ mercury-3.0]$ tar -xzvf ../mercury-3.0-install/apache-activemq-5.15.8-bin.tar.gz
[ mercury-3.0]$ cd /opt/mercury-3.0/apache-activemq-5.15.8/lib/
[ lib]$ cp /opt/mercury-3.0-install/postgresql-42.1.4.jar .
[ mercury-3.0]$ cd /opt/mercury-3.0/apache-activemq-5.15.8/bin/
[ bin]$ vim ../conf/activemq.xml
---------------------------------------------
# Zmiany w konfiguracji
---------------------------------------------
		<destinationPolicy>
		<policyMap>
			 <policyEntries>
				<policyEntry topic=">" >
					<!-- The constantPendingMessageLimitStrategy is used to prevent
					 slow topic consumers to block producers and affect other consumers
					 by limiting the number of messages that are retained
					 For more information, see:

					 http://activemq.apache.org/slow-consumer-handling.html

					-->
					<pendingMessageLimitStrategy>
						<constantPendingMessageLimitStrategy limit="1000"/>
					</pendingMessageLimitStrategy>
				</policyEntry>
>>>>>>>>>>>>>>>				
# dodajemy by wyekspirowane wiadomości nie wpadały do DLQ
		   <!-- Set the following policy on all queues using the '>' wildcard -->
		   <policyEntry queue=">">
			 <!-- 
			   Tell the dead letter strategy not to process expired messages
			   so that they will just be discarded instead of being sent to
			   the DLQ 
			 -->
			 <deadLetterStrategy>
			   <sharedDeadLetterStrategy processExpired="false" />
			 </deadLetterStrategy>
		   </policyEntry>
			 </policyEntries>
			</policyMap>
		</destinationPolicy>
>>>>>>>>>>>>>>>
# zmieniamy persistenceAdapter:
        <persistenceAdapter>
        <!--
            <kahaDB directory="${activemq.data}/kahadb"/>
        -->
        <jdbcPersistenceAdapter dataDirectory="${activemq.data}" createTablesOnStartup="false" dataSource="#postgresql-ds" lockKeepAlivePeriod="10000">
          <locker>
            <lease-database-locker lockAcquireSleepInterval="10000" dataSource="#postgresql-ds">
                <statements>
                    <!-- Default locker attributes and SQL statements may be overridden here 
                    using one or more <statements attribute_or_statement="value"/> entries: -->
                    <statements lockTableName="activemq_lock"/>
                </statements>
            </lease-database-locker>
          </locker>
        </jdbcPersistenceAdapter>
        </persistenceAdapter>
>>>>>>>>>>>>>>>
# dodajemy źródło danych bazy PostgreSQL (za końcem taga </broker>, przed  <import resource="jetty.xml"/>):		
	<bean id="postgresql-ds" class="org.postgresql.ds.PGPoolingDataSource" destroy-method="close">
	    <property name="serverName" value="172.19.94.232"/>
		<property name="databaseName" value="mercury-activemq"/>
		<property name="portNumber" value="5432"/>
		<property name="user" value="mercury"/>
		<property name="password" value="mrc3001.2020"/>
		<property name="dataSourceName" value="postgres"/>
		<property name="initialConnections" value="1"/>
		<property name="maxConnections" value="10"/>
	</bean>
>>>>>>>>>>>>>>>
# dodajemy konfigurację wirtualnych kolejek (za </shutdownHooks>, przed  </broker>):
	<destinationInterceptors>
		<virtualDestinationInterceptor>
			<virtualDestinations>
				<!-- kolejka zmian definicji parametrów (ParameterDefiniction) -->
				<compositeQueue name="mrc-pram-definition-registry-changes">
					<forwardTo>
						<queue physicalName="mrc-pram-definition-registry-changes-node1" />
					</forwardTo>
				</compositeQueue>
				<!-- kolejka zmian typów (TypeCase) -->
				<compositeQueue name="mrc-type-case-registry-changes">
					<forwardTo>
						<queue physicalName="mrc-type-case-registry-changes-node1" />
					</forwardTo>
				</compositeQueue>
				<!-- kolejka zmian parametrów typów (TypeParam) -->
				<compositeQueue name="mrc-type-param-registry-changes">
					<forwardTo>
						<queue physicalName="mrc-type-param-registry-changes-node1" />
					</forwardTo>
				</compositeQueue>
				<!-- kolejka zmian parametrów sprawy (CaseAttribute) -->
				<compositeQueue name="mrc-case-attribute-registry-changes">
					<forwardTo>
						<queue physicalName="mrc-case-attribute-registry-changes-node1" />
					</forwardTo>
				</compositeQueue>
				<!-- kolejka zmian związanych z zaindeksowanymi dokumentami Lucene -->
				<compositeQueue name="mrc-lucene-document-registry-changes">
					<forwardTo>
						<filteredDestination selector="sender &lt;&gt; 'node1'" queue="mrc-lucene-document-registry-changes-node1" />
					</forwardTo>
				</compositeQueue>
				<!-- kolejka budząca sekretarza indeksu Lucene -->
				<compositeQueue name="mrc-lucene-wakeup-registry-changes">
					<forwardTo>
						<filteredDestination selector="sender &lt;&gt; 'node1'" queue="mrc-lucene-wakeup-registry-changes-node1" />
					</forwardTo>
				</compositeQueue>
				<!-- kolejka monitorująca życie poszczególnych node'serwerów -->
				<compositeQueue name="mrc-heartbeat-registry-changes">
					<forwardTo>
						<filteredDestination selector="sender &lt;&gt; 'node1'" queue="mrc-heartbeat-registry-changes-node1" />
					</forwardTo>
				</compositeQueue>
			</virtualDestinations>
		</virtualDestinationInterceptor>
	</destinationInterceptors>

---------------------------------------------
[ bin]$ 
./activemq console

Tunel:
ssh -L 8161:172.19.94.231:8161 ibpm@172.19.94.231
http://localhost:8161/admin