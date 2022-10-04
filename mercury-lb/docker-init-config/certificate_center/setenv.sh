#!/bin/bash
##################################
# Script that loads general generation parameters as environment variables.
##################################

# ----------------------------------
# Archiver - not gtar everywhere
# Configuration for Linux:
# 	TAR_CMD=gtar
# Configuration for Cygwin:
TAR_CMD=tar
export TAR_CMD
# ----------------------------------

# Directory with the signing organization certificate
CA_DIR=./cacerts
CA_ROOT_FILE=sample_root_ca.crt
CA_CERT_FILE=sample_intermediate_ca.crt
CA_KEY_FILE=sample_intermediate_ca.pem
CONFIG_DIR=./config
TARGET_DIR=./target
DATABASE_DIR=./database
export CA_ROOT_FILE CA_DIR CA_CERT_FILE CA_KEY_FILE CONFIG_DIR TARGET_DIR DATABASE_DIR

# Certificate validity period
DAYS=1095 #3 years
export DAYS

# Key size
KEY_SIZE=4096
export KEY_SIZE

# The main configuration file for signing your certificates.
MAIN_CONF=$CONFIG_DIR/003_intermediate_ca_openssl.cnf
export MAIN_CONF
