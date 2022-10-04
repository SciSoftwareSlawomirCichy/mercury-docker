#!/bin/bash
##################################
# The script that creates the directory where the scripts will be generated
##################################

. ./setenv.sh

# We take the server name as an argument.
CN=$1
export CN

MAIN_CONF=$CONFIG_DIR/001_main_openssl.cnf
export MAIN_CONF

OUTPUT_CN_DIR=`echo "$CN" | sed -e 's/ *//g'`
OUTPUT_DIR=$TARGET_DIR/$OUTPUT_CN_DIR
export OUTPUT_DIR
mkdir -p $OUTPUT_DIR
echo "Folder $OUTPUT_DIR was created."

CONFIG_FILE_NAME="$OUTPUT_CN_DIR"
CONFIG_FILE_NAME+=_openssl.cnf

if test -f "$CONFIG_DIR/$CONFIG_FILE_NAME"; then
   # Someone has already prepared an individual configuration file
   echo "Custom config file $CONFIG_DIR/$CONFIG_FILE_NAME exists."
else
   cp $MAIN_CONF $CONFIG_DIR/$CONFIG_FILE_NAME
   echo "Configuration file $CONFIG_DIR/$CONFIG_FILE_NAME was initialized."
fi

echo "Certificate destination folder $CN." > "$OUTPUT_DIR/README.txt"

