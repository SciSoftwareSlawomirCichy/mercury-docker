#!/bin/bash
set -o pipefail
echo "**************************"
echo "* Starting Load Balancer Server "
echo "**************************"
cat /opt/docker-init-config/nginx.conf > /etc/nginx/nginx.conf

initConf() {
	echo "Init configuration cond.d..."
	cp -rf /opt/docker-init-config/conf/conf.d $NGINX_ROOT_DIR/conf
	MRC_CONF_FILE="$NGINX_ROOT_DIR/conf/conf.d/mercury.conf"
	echo "Init configuration $MRC_CONF_FILE..."
	cp -f "/opt/docker-init-config/conf/${HGDB_NODES}_mercury.conf" "$MRC_CONF_FILE"
	sed -i "s|SERVER_NAME|${SERVER_NAME}|g" $MRC_CONF_FILE
	sed -i "s|DOMAIN_NAME|${DOMAIN_NAME}|g" $MRC_CONF_FILE
	sed -i "s|HTTPS_PORT|${HTTPS_PORT}|g" $MRC_CONF_FILE
	echo "Init configuration options-ssl-nginx.conf..."
	cp -f /opt/docker-init-config/conf/options-ssl-nginx.conf $NGINX_ROOT_DIR/conf/options-ssl-nginx.conf
	cp -rf /opt/docker-init-config/static-html-directory/* $NGINX_ROOT_DIR/html
	cd /opt/certificate_center
	rm -rf *
	cp -rf /opt/docker-init-config/certificate_center/* /opt/certificate_center
	./init_oputput_dir.sh $SERVER_NAME.$DOMAIN_NAME
	./generate_server_cert.sh $SERVER_NAME.$DOMAIN_NAME
	echo "Copy certyficates to config dir..."
	cp -f "./target/$SERVER_NAME.$DOMAIN_NAME/server-cert.crt" $NGINX_ROOT_DIR/conf/singlecluster_hgdb_io.crt
	cp -f "./target/$SERVER_NAME.$DOMAIN_NAME/server-cert.key" $NGINX_ROOT_DIR/conf/singlecluster_hgdb_io.key
	cp -f "./target/$SERVER_NAME.$DOMAIN_NAME/dhparam.pem" $NGINX_ROOT_DIR/conf/singlecluster_hgdb_io.pem
	echo "Init SUCCESS"
}


DIR=/opt/nginx/conf
if [ "$(ls -A $DIR)" ]; then
	echo "Alredy configured..."
else
    initConf
fi

# Limit rozmiaru żądania (nginx zwraca HTTP 413 powyżej limitu): zmienna NGINX_CLIENT_MAX_BODY_SIZE (domyślnie 10m).
# Stosowany przy każdym starcie, bo plik conf.d/proxy.conf leży w woluminie i nie jest odtwarzany po pierwszej inicjalizacji.
applyClientMaxBodySize() {
	local size="${NGINX_CLIENT_MAX_BODY_SIZE:-10m}"
	local proxy_conf="$NGINX_ROOT_DIR/conf/conf.d/proxy.conf"
	if ! echo "$size" | grep -Eq '^[0-9]+[kKmMgG]?$'; then
		echo "Niepoprawna wartość NGINX_CLIENT_MAX_BODY_SIZE='$size' (np. 10m, 64m, 1g). Zostaje poprzednia wartość."
		return
	fi
	if [ -f "$proxy_conf" ]; then
		if grep -q '^client_max_body_size' "$proxy_conf"; then
			sed -i "s|^client_max_body_size.*|client_max_body_size    ${size};|" "$proxy_conf"
		else
			echo "client_max_body_size    ${size};" >> "$proxy_conf"
		fi
		echo "client_max_body_size = ${size}"
	fi
}
applyClientMaxBodySize

#touch /var/log/nginx/access.log
#tail -f /var/log/nginx/access.log
# exec: nginx przejmuje PID 1 i sam obsluguje SIGTERM (bez exec powloka ignorowala sygnal i kubelet konczyl pod przez SIGKILL)
exec /usr/sbin/nginx -g "daemon off;"
