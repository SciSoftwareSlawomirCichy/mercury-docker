#!/bin/bash
##################################
# Script generating / signing the Authentication certificate
# server based on the provided request.
#
# Before running in a directory named $OUTPUT_DIR, be sure to
# put the file with the request. The file should be named custom-req.pem.
##################################

. ./setenv.sh

# We take the server name as an argument.
CN=$1
export CN

OUTPUT_CN_DIR=`echo "$CN" | sed -e 's/ *//g'`
OUTPUT_DIR=$TARGET_DIR/$OUTPUT_CN_DIR
export OUTPUT_DIR

echo "Start certificate generation..."
openssl ca\
 -config "$MAIN_CONF"\
 -in "$OUTPUT_DIR/custom-req.pem"\
 -days $DAYS\
 -out "$OUTPUT_DIR/server-cert.pem"

$TAR_CMD -czvf "$TARGET_DIR/$OUTPUT_CN_DIR-certs.tar.gz" "$OUTPUT_DIR"/*.p??
echo "SUCCESS! Certs are available in archive file $TARGET_DIR/$OUTPUT_CN_DIR-certs.tar.gz"
