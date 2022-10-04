#!/bin/bash

sed -i "s|HGDB_USER_PASSWORD|${HGDB_USER_PASSWORD}|g" 01-init-mercury-databases.sql
