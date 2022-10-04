#!/bin/bash

echo "ALTER USER mercury WITH PASSWORD '${HGDB_USER_PASSWORD}';" >> /docker-entrypoint-initdb.d/01-init-mercury-databases.sql
