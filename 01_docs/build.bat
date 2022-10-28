cd ..\postgresql
docker build -f Dockerfile -t ibpm/postgres:mercury-hgdb-3.0 .
cd ..\activemq
docker build -f Dockerfile -t ibpm/activemq:mercury-hgdb-3.0 .
cd ..\openldap
docker build -f Dockerfile -t ibpm/openldap:mercury-hgdb-3.0 .
cd ..\poi-server
docker build -f Dockerfile -t ibpm/poi-server:mercury-hgdb-3.0 .
cd ..\ehcache
docker build -f Dockerfile -t ibpm/ehcache:mercury-hgdb-3.0 .
cd ..\mercury-3.0
docker build -f Dockerfile -t ibpm/mercury:mercury-hgdb-3.0.3.2.10 .
cd ..\mercury-lb
docker build -f Dockerfile -t ibpm/mercury-lb:mercury-hgdb-3.0 .
cd ..\mercury-two-node-cluster
docker compose --env-file mercury-hgdb.env up
cd ..\01_docs