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

ENV LDAP_ORG_DC=sample
ENV LDAP_OLC_SUFFIX=dc=${LDAP_ORG_DC},dc=example,dc=com
ENV LDAP_ROOT_CN=Manager
ENV LDAP_ROOT_DN=cn=${LDAP_ROOT_CN},${LDAP_OLC_SUFFIX}
ENV LDAP_ROOT_PASSWD=secret
ENV VER=2.6.3

RUN cd /etc/yum.repos.d/
RUN sed -i 's/mirrorlist/#mirrorlist/g' /etc/yum.repos.d/CentOS-*
RUN sed -i 's|#baseurl=http://mirror.centos.org|baseurl=http://vault.centos.org|g' /etc/yum.repos.d/CentOS-*

RUN dnf install wget vim cyrus-sasl-devel libtool-ltdl-devel openssl-devel libdb-devel make libtool autoconf tar gcc perl perl-devel nginx net-tools -y \
 &&  dnf groupinstall "Development Tools" -y
RUN useradd -r -M -d /var/lib/openldap -u 55 -s /usr/sbin/nologin ldap \
 && wget https://www.openldap.org/software/download/OpenLDAP/openldap-release/openldap-$VER.tgz \
 && tar xzf openldap-$VER.tgz \
 && mv openldap-$VER /opt \
 && mkdir -p /opt/service

WORKDIR /opt/openldap-$VER
RUN ./configure --prefix=/usr --sysconfdir=/etc \
--enable-debug --with-tls=openssl --with-cyrus-sasl --enable-dynamic \
--enable-crypt --enable-spasswd --enable-slapd --enable-modules \
--enable-rlookups \
 && make depend \
 && make \
 && make install \
 && dnf group remove "Development Tools" -y


COPY schemas/* /etc/openldap/schema
COPY service/* /opt/service
COPY init/slapd.ldif /etc/openldap/slapd.ldif.docker-init
COPY modify /opt/modify

ENV LDAP_TECHNICAL_USER_CN=FrontendAccount
ENV LDAP_TECHNICAL_USER_PASSWD=secret

RUN chmod a-x /etc/openldap/schema/* \
 && chmod a-w /etc/openldap/schema/* \
 && chmod a+r /etc/openldap/schema/* \
 && mkdir -p /var/lib/openldap \ 
 && mkdir -p /etc/openldap/slapd.d \
 && chown -R ldap:ldap /var/lib/openldap \
 && chown root:ldap /etc/openldap/slapd.conf \
 && chmod 640 /etc/openldap/slapd.conf \
 && rm -rf /tmp/* \
 && rm -rf /var/tmp/*

VOLUME ["/var/lib/openldap", "/etc/openldap/slapd.d"]
EXPOSE 80 389 636
WORKDIR /opt/service
CMD ["/bin/sh", "-c", "/opt/service/startServer.sh"]

