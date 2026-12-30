# Obraz bazowy: AlmaLinux 9 (zgodny z RHEL 9, wspierany do 2032, aktualizowany co miesiąc). CentOS 8 jest po końcu wsparcia.
# Inny obraz bazowy (np. z lokalnego rejestru): docker build --build-arg BASE_IMAGE=...
ARG BASE_IMAGE=almalinux:9
FROM ${BASE_IMAGE}

RUN dnf install -y wget nginx mod_ssl openssl net-tools hostname \
 && dnf clean all \
 && rm -rf /var/cache/dnf

ENV NGINX_ROOT_DIR=/opt/nginx
# Default value of count Mercury (HGDB) nodes
# Variable can use values:
# 1 - one node called "node1"
# 2 - two nodes: "node1" and "node2"
# 3 - three nodes: "node1", "node2" and "node3"
ENV HGDB_NODES=1
ENV SERVER_NAME=mercury-docker
ENV DOMAIN_NAME=hgdb.io
ENV HTTPS_PORT=1443
ENV COUNTRY=PL
ENV STATE=pomorskie
ENV CITY=Bojano
ENV ORG_NAME="Sci Software"

RUN mkdir -p $NGINX_ROOT_DIR/conf\
 && mkdir -p $NGINX_ROOT_DIR/html\
 && mkdir -p /opt/certificate_center
COPY docker-init-config /opt/docker-init-config
COPY service/startServer.sh $NGINX_ROOT_DIR


VOLUME ["/opt/nginx/conf", "/opt/nginx/html", "/opt/certificate_center"]
EXPOSE 80 443
WORKDIR $NGINX_ROOT_DIR
CMD ["/bin/sh", "-c", "/opt/nginx/startServer.sh"]
