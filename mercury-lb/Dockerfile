FROM centos:8
ENV container docker
RUN (cd /lib/systemd/system/sysinit.target.wants/; for i in *; do [ $i == \
systemd-tmpfiles-setup.service ] || rm -f $i; done); \
rm -f /lib/systemd/system/multi-user.target.wants/*;\
rm -f /etc/systemd/system/*.wants/*;\
rm -f /lib/systemd/system/local-fs.target.wants/*; \
rm -f /lib/systemd/system/sockets.target.wants/*udev*; \
rm -f /lib/systemd/system/sockets.target.wants/*initctl*; \
rm -f /lib/systemd/system/basic.target.wants/*;\
rm -f /lib/systemd/system/anaconda.target.wants/*;

RUN cd /etc/yum.repos.d/
RUN sed -i 's/mirrorlist/#mirrorlist/g' /etc/yum.repos.d/CentOS-*
RUN sed -i 's|#baseurl=http://mirror.centos.org|baseurl=http://vault.centos.org|g' /etc/yum.repos.d/CentOS-*

RUN dnf install wget vim nginx mod_ssl net-tools -y 

ENV NGINX_ROOT_DIR=/opt/nginx
# Default value of count Mercury (HGDB) nodes
# Variable can use values:
# 1 - one node called "node1"
# 2 - two nodes: "node1" and "node2"
# 3 - three nodes: "node1", "node2" and "node3"
ENV HGDB_NODES 1
ENV SERVER_NAME mercury-docker
ENV DOMAIN_NAME hgdb.io
ENV HTTPS_PORT 1443
ENV COUNTRY PL
ENV STATE pomorskie
ENV CITY Bojano
ENV ORG_NAME Sci Software

RUN mkdir -p $NGINX_ROOT_DIR/conf\
 && mkdir -p $NGINX_ROOT_DIR/html\
 && mkdir -p /opt/certificate_center
COPY docker-init-config /opt/docker-init-config
COPY service/startServer.sh $NGINX_ROOT_DIR


VOLUME ["/opt/nginx/conf", "/opt/nginx/html", "/opt/certificate_center"]
EXPOSE 80 443
WORKDIR $NGINX_ROOT_DIR
CMD ["/bin/sh", "-c", "/opt/nginx/startServer.sh"]
