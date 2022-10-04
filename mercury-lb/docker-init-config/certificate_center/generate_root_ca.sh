#!/bin/bash
##################################
# Script generating the CA certificate
# Root authority certificate
##################################

. ./setenv.sh

CURR_DATE=`date '+%Y%m%d%H%M%S'`
export CURR_DATE

OUTPUT_DIR=$CA_DIR
export OUTPUT_DIR

CA_KEY_FILE=sample_root_ca.pem
CA_CERT_FILE=sample_root_ca.crt
CA_PKCS12_FILE=sample_root_ca.p12

#CN=$1
#FRENDLY_NAME=$2
CN="Mercury (HgDB) 3.0 Sample Root CA"
FRENDLY_NAME="HgDB_3_0_Root_CA"
export CN FRENDLY_NAME

DAYS=7300 #20 lata
export DAYS

CA_CONF=$CONFIG_DIR/002_root_ca_openssl.cnf
export CA_CONF

if [ -f "$CA_DIR/$CA_CERT_FILE" ]
then
 #Copy existed certs...
 echo "Backup of old certs..."
 cp "$CA_DIR/$CA_KEY_FILE"  "$CA_DIR/$CURR_DATE.$CA_KEY_FILE"
 cp "$CA_DIR/$CA_CERT_FILE" "$CA_DIR/$CURR_DATE.$CA_CERT_FILE"
fi

# -- First method --
#openssl genrsa $KEY_SIZE > "$CA_DIR/$CA_KEY_FILE"
#openssl req\
# -new -x509 -nodes\
# -config $CA_CONF\
# -key "$CA_DIR/$CA_KEY_FILE"\
# -days $DAYS\
# > "$CA_DIR/$CA_CERT_FILE"

# -- Secon method --
openssl req -new -sha256 -x509 -nodes\
 -config $CA_CONF\
 -newkey rsa:$KEY_SIZE\
 -days $DAYS\
 -keyout "$CA_DIR/$CA_KEY_FILE"\
 -out "$CA_DIR/$CA_CERT_FILE"
 
echo "Start to create PKCS12..."
openssl pkcs12 -export\
 -name "$FRENDLY_NAME"\
 -out "$CA_DIR/$CA_PKCS12_FILE"\
 -inkey "$CA_DIR/$CA_KEY_FILE"\
 -in "$CA_DIR/$CA_CERT_FILE"
 
# I am changing permissions to files with CA certificates...
chmod 600 $CA_DIR/$CA_KEY_FILE
chmod 600 $CA_DIR/$CA_CERT_FILE
echo "SUCCESS! Certs are available in folder $CA_DIR"
