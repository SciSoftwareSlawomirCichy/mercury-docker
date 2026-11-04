# Obraz bazowy: AlmaLinux 9 (zgodny z RHEL 9, wspierany do 2032, aktualizowany co miesiąc). CentOS 8 jest po końcu wsparcia.
# Inny obraz bazowy (np. z lokalnego rejestru): docker build --build-arg BASE_IMAGE=...
ARG BASE_IMAGE=almalinux:9
FROM ${BASE_IMAGE}

ENV LDAP_ORG_DC=sample
ENV LDAP_OLC_SUFFIX=dc=${LDAP_ORG_DC},dc=example,dc=com
ENV LDAP_ROOT_CN=Manager
ENV LDAP_ROOT_DN=cn=${LDAP_ROOT_CN},${LDAP_OLC_SUFFIX}
ENV LDAP_ROOT_PASSWD=secret
ENV VER=2.6.16


# narzędzia kompilacji OpenLDAP (grupa "Development Tools" jest usuwana po kompilacji); pakiety -devel są w repozytorium CRB
RUN dnf install -y dnf-plugins-core \
 && dnf config-manager --set-enabled crb \
 && dnf install -y wget cyrus-sasl-devel libtool-ltdl-devel openssl-devel libxcrypt-devel make libtool autoconf tar gzip gcc perl nginx net-tools hostname \
 && dnf group install -y "Development Tools"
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

