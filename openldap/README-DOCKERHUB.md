# OpenLDAP for IBPM Mercury (HgDB)

OpenLDAP Software is an Open Source suite of directory software developed by the Internet community, is a implementation of the Lightweight Directory Access Protocol (LDAP). You can read about that product on page [https://www.openldap.org/](https://www.openldap.org/).

## About project

The image is built on the official Ubuntu image available on DockerHub: [Ubuntu](https://hub.docker.com/_/ubuntu) (26.04) with the distribution package `slapd` (OpenLDAP **2.6.13**; no compilation from source). It is preconfigured with the sample entries needed by IBPM Mercury (HgDB). The image is published for the `linux/amd64` platform. The image definition is in the repository [docker-openldap](https://github.com/slawascichy/docker-openldap).

The image is a part of docker composes:
- [mercury-single-node](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-single-node) - compose of single node cluster of IBPM Mercury (HgDB).
- [mercury-two-node-cluster](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-two-node-cluster) - compose of two-nodes cluster of IBPM Mercury (HgDB).
- [mercury-three-node-cluster](https://github.com/SciSoftwareSlawomirCichy/mercury-docker/tree/main/mercury-three-node-cluster) - compose of three-nodes cluster of IBPM Mercury (HgDB).

## Trial images

The images published on Docker Hub are **trial images**: they let you quickly set up a DEV environment. For a production installation (your own base image, another database, your own JDBC driver, your own passwords and settings) build your own images from the [mercury-docker](https://github.com/SciSoftwareSlawomirCichy/mercury-docker) project.

## Image tags

The tag is `<slapd version>-ubuntu-<Ubuntu version>`, e.g. `scisoftware/openldap:2.6.13-ubuntu-26.04`.

## Predefined schemas

During the first start of the service, the database is initialized with the supported schemas. The following objectClass definitions are characteristic of this LDAP database:
- `cszuPrivs` - additional attributes used in authentication and authorization mechanisms for groups and users; schema based on **"Central System 'Z' of management Users (CSZU)"** standard (`cszuAttrs` is deprecated, use `cszuPrivs`).
- `cszuUser` - additional attributes used in authentication and authorization mechanisms for users.
- `cszuGroup` - additional attributes used in authentication and authorization mechanisms for groups.
- `aDPerson` - additional attributes allowing the simulation of mechanisms characteristic for MS Active Directory (AD).

The definitions of the schemas are in the [docker-openldap](https://github.com/slawascichy/docker-openldap) repository.

## Predefined entries

During the first start of the service, the database is initialized with predefined entries (`${LDAP_OLC_SUFFIX}` is the value of the variable of the same name):
- Four organization units (OU):
  - ``ou=Groups,${LDAP_OLC_SUFFIX}`` for user groups entries
  - ``ou=People,${LDAP_OLC_SUFFIX}`` for users entries
  - ``ou=Technical,${LDAP_OLC_SUFFIX}`` for technical users entries; user entries from the OU have read privileges to all entries; you can use them in connection definition for external systems
  - ``ou=Admins,${LDAP_OLC_SUFFIX}`` for administrators entries; user entries from the OU have write privileges to all entries
- Predefined group entries:
  - ``cn=mrc-admin,ou=Groups,${LDAP_OLC_SUFFIX}`` - group with administrator privileges to IBPM Mercury (HgDB) system
  - ``cn=mrc-user,ou=Groups,${LDAP_OLC_SUFFIX}`` - group with user privileges to IBPM Mercury (HgDB) system
- Predefined user entries:
  - ``${LDAP_ROOT_DN}`` - LDAP manager, has all privileges to all entries; the password is defined in the ``LDAP_ROOT_PASSWD`` environment variable
  - ``cn=Administrator,ou=Admins,${LDAP_OLC_SUFFIX}`` and ``uid=ldapui,ou=Admins,${LDAP_OLC_SUFFIX}`` - administrators, have write privileges to all entries
  - ``cn=${LDAP_TECHNICAL_USER_CN},ou=Technical,${LDAP_OLC_SUFFIX}`` (default ``FrontendAccount``) - technical user, has read privileges to all entries; used by IBPM Mercury (HgDB) to connect to LDAP
  - ``uid=mrcmanager,ou=People,${LDAP_OLC_SUFFIX}`` - sample user with administrator privileges to IBPM Mercury (HgDB) system
  - ``uid=mrcuser,ou=People,${LDAP_OLC_SUFFIX}`` - sample user with user privileges to IBPM Mercury (HgDB) system

The passwords of the entries other than the manager are defined in the ``LDAP_TECHNICAL_USER_PASSWD`` environment variable. **All default passwords (`secret`) must be changed in a production environment.**

## Run image

Environment variables (the value in brackets is the default value of the image):

| Name       | Description |
|------------|-------------|
| LDAP_ORG_DC | acronym of organization name e.g. "scisoftware" (sample) |
| LDAP_OLC_SUFFIX | main root DN (Distinguished Name) by pattern: dc=${LDAP_ORG_DC},dc=example,dc=com; e.g. "dc=scisoftware,dc=pl" (dc=sample,dc=example,dc=com) |
| LDAP_ROOT_CN | admin user CN (Common Name) attribute, e.g. "manager" (Manager) |
| LDAP_ROOT_DN | admin user DN by pattern: cn=${LDAP_ROOT_CN},${LDAP_OLC_SUFFIX} (cn=Manager,dc=sample,dc=example,dc=com) |
| LDAP_ROOT_PASSWD | admin user password (secret) |
| LDAP_TECHNICAL_USER_CN | technical user name, with read privileges to all entries (FrontendAccount) |
| LDAP_TECHNICAL_USER_PASSWD | passwords of the technical, administrator and sample users (secret) |

Ports: 389 (LDAP) and 636 (LDAPS).

Required volumes:

| Name       | Description |
|------------|-------------|
| /var/lib/ldap | LDAP database' files directory |
| /etc/ldap/slapd.d | LDAP database' configuration files directory |

For running the container based on the image you can use docker command:

- Linux

```bash
docker run -d --name mercury-openldap-test \
 -p 389:389 -p 636:636 \
 -e LDAP_ORG_DC=scisoftware \
 -e LDAP_OLC_SUFFIX=dc=scisoftware,dc=pl \
 -e LDAP_ROOT_CN=manager \
 -e LDAP_ROOT_DN=cn=manager,dc=scisoftware,dc=pl \
 -e LDAP_ROOT_PASSWD=secret \
 -e LDAP_TECHNICAL_USER_CN=FrontendAccount \
 -e LDAP_TECHNICAL_USER_PASSWD=secret \
 -v openldap_ldap:/var/lib/ldap \
 -v openldap_slapd-d:/etc/ldap/slapd.d \
 scisoftware/openldap:2.6.13-ubuntu-26.04
```

- Windows, PowerShell

```powershell
docker run -d --name mercury-openldap-test `
 -p 389:389 -p 636:636 `
 -e LDAP_ORG_DC=scisoftware `
 -e LDAP_OLC_SUFFIX=dc=scisoftware,dc=pl `
 -e LDAP_ROOT_CN=manager `
 -e LDAP_ROOT_DN=cn=manager,dc=scisoftware,dc=pl `
 -e LDAP_ROOT_PASSWD=secret `
 -e LDAP_TECHNICAL_USER_CN=FrontendAccount `
 -e LDAP_TECHNICAL_USER_PASSWD=secret `
 -v openldap_ldap:/var/lib/ldap `
 -v openldap_slapd-d:/etc/ldap/slapd.d `
 scisoftware/openldap:2.6.13-ubuntu-26.04
```

Use empty volumes for the first start. The data of the earlier image of this project (`ibpm/openldap`, CentOS based) cannot be reused, because the directories of that image were different.

## Source and documentation

The image definition and the documentation: [https://github.com/slawascichy/docker-openldap](https://github.com/slawascichy/docker-openldap). The compositions: [https://github.com/SciSoftwareSlawomirCichy/mercury-docker](https://github.com/SciSoftwareSlawomirCichy/mercury-docker).
