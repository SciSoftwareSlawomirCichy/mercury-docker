# OpenLDAP

The OpenLDAP image used by the compositions in this repository is **not built here**. It is the maintained image `scisoftware/openldap:2.6.13-ubuntu-26.04` (Ubuntu with the distribution package `slapd`, no compilation from source), defined in the `docker-openldap` repository ([https://github.com/slawascichy/docker-openldap](https://github.com/slawascichy/docker-openldap)), with the sample entries needed by Mercury DB (groups `mrc-admin` and `mrc-user`, users `mrcmanager` and `mrcuser`, the technical user `FrontendAccount`).

Earlier versions of this directory contained a CentOS 8 based image compiled from the OpenLDAP sources (`ibpm/openldap:mercury-hgdb-3.0`). CentOS 8 reached end of life, so the image was replaced.

## Usage

- Compositions: `mercury-single-node`, `mercury-two-node-cluster` and `mercury-three-node-cluster` use `scisoftware/openldap:2.6.13-ubuntu-26.04` (prefix of an internal registry: variable `HGDB_REGISTRY`). Environment variables
  are the same as before (`LDAP_ORG_DC`, `LDAP_OLC_SUFFIX`, `LDAP_ROOT_CN`, `LDAP_ROOT_PASSWD`, `LDAP_TECHNICAL_USER_CN`,`LDAP_TECHNICAL_USER_PASSWD`).
- Volumes: `/var/lib/ldap` (database) and `/etc/ldap/slapd.d` (configuration). They differ from the old image (`/var/lib/openldap`, `/etc/openldap/slapd.d`), so data of the old image cannot be reused; start with empty directories.
- Development container: `bin/openldap-dev-start.sh` creates a standalone container named `openldap` from this image (ports 389 and 636, volumes `openldap_ldap` and `openldap_slapd-d`).
- Image source and documentation: the `docker-openldap` repository (`README.md`, `workspace.txt`).
