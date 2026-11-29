\c mercury-ldap
DROP TABLE IF EXISTS MRC_LDAP_OAUTH_TOKENS;
create table MRC_LDAP_OAUTH_TOKENS (access_token varchar(255) not null,	access_token_expiry_date BIGINT not null,refresh_token varchar(255), refresh_token_expiry_date BIGINT,	scope varchar(256), user_name varchar(4000) not null, refresh_token_requests BIGINT, client_id varchar(256) not null, client_secret varchar(256) not null, client_ip varchar(128) not null, PRIMARY KEY (access_token));
CREATE UNIQUE INDEX MRC_LDAP_OAUTH_REFRESH_TOKEN_I on MRC_LDAP_OAUTH_TOKENS (refresh_token);
CREATE UNIQUE INDEX MRC_LDAP_OAUTH_USER_NAME_I on MRC_LDAP_OAUTH_TOKENS (user_name, client_id, client_secret, scope);

DROP TABLE IF EXISTS MRC_LDAP_OAUTH_CONFIG;
create table MRC_LDAP_OAUTH_CONFIG (item_id varchar(255) not null, app_id varchar(255) not null, context_pattern varchar(255) not null, client_id varchar(255) not null, client_secret varchar(255) not null, scope varchar(255) not null	);
CREATE UNIQUE INDEX MRC_LDAP_OAUTH_CONFIG_I on MRC_LDAP_OAUTH_CONFIG (item_id);

DROP TABLE IF EXISTS MRC_LDAP_OAUTH_SERVICE;
create table MRC_LDAP_OAUTH_SERVICE (client_id varchar(255) not null, client_secret varchar(255) not null, access_token_expiry BIGINT, refresh_token_expiry BIGINT, refresh_token_max BIGINT, access_token_uri varchar(255) not null	);
CREATE UNIQUE INDEX MRC_LDAP_OAUTH_SERVICE_I on MRC_LDAP_OAUTH_SERVICE (client_id, client_secret);

INSERT INTO public.mrc_ldap_oauth_config
(item_id, app_id, context_pattern, client_id, client_secret, "scope")
VALUES('001', 'mercury-ws-app', '/rest/service/**', 'GIUPortalClient', 'sEcrEt367GBPM', 'mrc-user,mrc-useradmin,mrc-sysadmin');

INSERT INTO public.mrc_ldap_oauth_config
(item_id, app_id, context_pattern, client_id, client_secret, "scope")
VALUES('002', 'mercury-ws-app', '/rest/service/**', 'GIUSoapUIClient', 'sEcrEt367GBPM', 'mrc-user,mrc-useradmin,mrc-sysadmin');

INSERT INTO public.mrc_ldap_oauth_config
(item_id, app_id, context_pattern, client_id, client_secret, "scope")
VALUES('003', 'mercury-ws-app', '/xml/**', 'GIUSoapUIClient', 'sEcrEt367GBPM', 'mrc-user,mrc-useradmin,mrc-sysadmin');

INSERT INTO public.mrc_ldap_oauth_config
(item_id, app_id, context_pattern, client_id, client_secret, "scope")
VALUES('004', 'mercury-gui-registry', '/rest/**', 'GIUSoapUIClient', 'sEcrEt367GBPM', 'mrc-user,mrc-useradmin,mrc-sysadmin');

INSERT INTO public.mrc_ldap_oauth_config
(item_id, app_id, context_pattern, client_id, client_secret, "scope")
VALUES('005', 'mercury-gui-registry', '/rest/**', 'GIUPortalClient', 'sEcrEt367GBPM', 'mrc-user,mrc-useradmin,mrc-sysadmin');

INSERT INTO public.mrc_ldap_oauth_service
(client_id, client_secret, access_token_expiry, refresh_token_expiry, refresh_token_max, access_token_uri)
VALUES('GIUSoapUIClient', 'sEcrEt367GBPM', 7200, 5000, 1000, '/rest/token');

INSERT INTO public.mrc_ldap_oauth_service
(client_id, client_secret, access_token_expiry, refresh_token_expiry, refresh_token_max, access_token_uri)
VALUES('GIUPortalClient', 'sEcrEt367GBPM', 7200, 5000, 1000, '/rest/token');


DROP TABLE IF EXISTS MRC_LDAP_INT_USERS ;
create table MRC_LDAP_INT_USERS (user_name varchar(128) not null, full_name varchar(256), passwd varchar(256) not null, expiry_date BIGINT not null, PRIMARY KEY (user_name));

insert into MRC_LDAP_INT_USERS values ('admin', 'Domyślny administrator systemowy', 'fe6a6f4dcf706093e8bbb14e696528a5349d910f', 2004682620000);
insert into MRC_LDAP_INT_USERS values ('lu2hgdb', 'Konto techniczne lu2hgdb-load (import danych testowych)', '0000000000000000000000000000000000000000', 2004682620000);

DROP TABLE IF EXISTS MRC_LDAP_INT_ROLES_MAP ;
create table MRC_LDAP_INT_ROLES_MAP (paricipant_name varchar(128) not null, paricipant_type varchar(1) not null, role_name varchar(256) not null, PRIMARY KEY (paricipant_name, paricipant_type,  role_name));
ALTER TABLE MRC_LDAP_INT_ROLES_MAP ADD CONSTRAINT MRC_LDAP_INT_ROLES_MAP_PT CHECK (paricipant_type IN ('U', 'G'));
CREATE INDEX MRC_LDAP_INT_ROLES_MAP_PN on MRC_LDAP_INT_ROLES_MAP (paricipant_name);

insert into MRC_LDAP_INT_ROLES_MAP values ('mrc-user', 'G', 'mrc-user');
insert into MRC_LDAP_INT_ROLES_MAP values ('mrc-user', 'G', 'mrc-useradmin');

insert into MRC_LDAP_INT_ROLES_MAP values ('mrc-sysadmin', 'G', 'mrc-sysadmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('mrc-useradmin', 'G', 'mrc-useradmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('mrc-groupadmin', 'G', 'mrc-groupadmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('mrc-serviceadmin', 'G', 'mrc-serviceadmin');

insert into MRC_LDAP_INT_ROLES_MAP values ('mrc-admin', 'G', 'mrc-sysadmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('mrc-admin', 'G', 'mrc-serviceadmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('mrc-admin', 'G', 'mrc-user');

insert into MRC_LDAP_INT_ROLES_MAP values ('admin', 'U', 'mrc-sysadmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('admin', 'U', 'mrc-useradmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('admin', 'U', 'mrc-groupadmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('admin', 'U', 'mrc-serviceadmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('admin', 'U', 'mrc-user');
insert into MRC_LDAP_INT_ROLES_MAP values ('lu2hgdb', 'U', 'mrc-user');
insert into MRC_LDAP_INT_ROLES_MAP values ('lu2hgdb', 'U', 'mrc-admin');

insert into MRC_LDAP_INT_ROLES_MAP values ('admins', 'G', 'mrc-sysadmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('admins', 'G', 'mrc-useradmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('admins', 'G', 'mrc-groupadmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('admins', 'G', 'mrc-serviceadmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('admins', 'G', 'mrc-user');

insert into MRC_LDAP_INT_ROLES_MAP values ('CKJAV-Team', 'G', 'mrc-sysadmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('CKJAV-Team', 'G', 'mrc-useradmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('CKJAV-Team', 'G', 'mrc-groupadmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('CKJAV-Team', 'G', 'mrc-serviceadmin');
insert into MRC_LDAP_INT_ROLES_MAP values ('CKJAV-Team', 'G', 'mrc-user');

DROP TABLE IF EXISTS MRC_LDAP_SRVICES_REQ_ROLES;
DROP TABLE IF EXISTS MRC_LDAP_HOST2SRVICE ;
DROP TABLE IF EXISTS MRC_LDAP_HOSTS ;
create table MRC_LDAP_HOSTS (host_name varchar(128) not null, is_active varchar(5) DEFAULT 'true' not null , description varchar(256), manifest TEXT, PRIMARY KEY (host_name));
ALTER TABLE MRC_LDAP_HOSTS ADD CONSTRAINT MRC_LDAP_HOSTS_ACTIV CHECK (is_active IN ('true', 'false'));
insert into MRC_LDAP_HOSTS (HOST_NAME) values ('localhost');

DROP TABLE IF EXISTS MRC_LDAP_SRVICES ;
DROP TABLE IF EXISTS MRC_LDAP_SRVICE_TYPES ;
create table MRC_LDAP_SRVICE_TYPES (service_type varchar(128) not null, description varchar(256), PRIMARY KEY (service_type));
insert into MRC_LDAP_SRVICE_TYPES (service_type) values ('SQLDB');
insert into MRC_LDAP_SRVICE_TYPES (service_type) values ('noSQLDB');
insert into MRC_LDAP_SRVICE_TYPES (service_type) values ('WebApp');
insert into MRC_LDAP_SRVICE_TYPES (service_type) values ('DevApp');
insert into MRC_LDAP_SRVICE_TYPES (service_type) values ('WS');
insert into MRC_LDAP_SRVICE_TYPES (service_type) values ('BPM');
insert into MRC_LDAP_SRVICE_TYPES (service_type) values ('CONSOLE');
insert into MRC_LDAP_SRVICE_TYPES (service_type) values ('Network');

create table MRC_LDAP_SRVICES (service_name varchar(128) not null, service_type varchar(128), description varchar(256), manifest TEXT, PRIMARY KEY (service_name), CONSTRAINT MRC_LDAP_SRVICES_FK1  FOREIGN KEY (service_type)   REFERENCES MRC_LDAP_SRVICE_TYPES (service_type));
insert into MRC_LDAP_SRVICES (service_name, service_type) values ('shell', 'CONSOLE');
insert into MRC_LDAP_SRVICES (service_name, service_type) values ('ALFRESCO', 'WebApp');
insert into MRC_LDAP_SRVICES (service_name, service_type) values ('JENKINS', 'WebApp');
insert into MRC_LDAP_SRVICES (service_name, service_type) values ('DP', 'CONSOLE');
insert into MRC_LDAP_SRVICES (service_name, service_type) values ('BPMPC', 'BPM');
insert into MRC_LDAP_SRVICES (service_name, service_type) values ('EXO', 'WebApp');
insert into MRC_LDAP_SRVICES (service_name, service_type) values ('JIRA', 'WebApp');
insert into MRC_LDAP_SRVICES (service_name, service_type) values ('ODM', 'WebApp');
insert into MRC_LDAP_SRVICES (service_name, service_type) values ('SONAR', 'DevApp');
insert into MRC_LDAP_SRVICES (service_name, service_type) values ('GIT', 'DevApp');
insert into MRC_LDAP_SRVICES (service_name, service_type) values ('NEXUS', 'DevApp');
insert into MRC_LDAP_SRVICES (service_name, service_type) values ('VPN', 'Network');
insert into MRC_LDAP_SRVICES (service_name, service_type) values ('Wiki', 'WebApp');

create table MRC_LDAP_HOST2SRVICE (host_name varchar(128) not null, service_name varchar(128) not null, is_active varchar(5) DEFAULT 'true' not null ,  description varchar(256), manifest TEXT, PRIMARY KEY (host_name, service_name),  CONSTRAINT MRC_LDAP_HOST2SRVICE_FK1  FOREIGN KEY (host_name) REFERENCES MRC_LDAP_HOSTS (host_name), CONSTRAINT MRC_LDAP_HOST2SRVICE_FK2 FOREIGN KEY (service_name) REFERENCES MRC_LDAP_SRVICES (service_name));
ALTER TABLE MRC_LDAP_HOST2SRVICE ADD CONSTRAINT MRC_LDAP_HOST2SRVICE_ACTIV CHECK (is_active IN ('true', 'false'));
CREATE INDEX MRC_LDAP_HOST2SRVICE_FK1_I on MRC_LDAP_HOST2SRVICE (host_name);
CREATE INDEX MRC_LDAP_HOST2SRVICE_FK2_I on MRC_LDAP_HOST2SRVICE (service_name);

insert into MRC_LDAP_HOST2SRVICE (host_name, service_name) values ('localhost','shell');

create table MRC_LDAP_SRVICES_REQ_ROLES (host_name varchar(128) not null, service_name varchar(128) not null, role_name varchar(128) not null, ldap_group_dn varchar(256), PRIMARY KEY (host_name, service_name, role_name), CONSTRAINT MRC_LDAP_SRVICES_REQ_ROLES_FK1 FOREIGN KEY (host_name, service_name) REFERENCES MRC_LDAP_HOST2SRVICE (host_name, service_name));
CREATE INDEX MRC_LDAP_SRVICES_REQ_HOS_FK1_I on MRC_LDAP_SRVICES_REQ_ROLES (host_name);  
CREATE INDEX MRC_LDAP_SRVICES_REQ_SRV_FK1_I on MRC_LDAP_SRVICES_REQ_ROLES (service_name);  

DROP TABLE IF EXISTS MRC_LDAP_ENTRY_HISTORY;
create table MRC_LDAP_ENTRY_HISTORY (ldap_entry_name varchar(128) not null, ldap_entry_dn varchar(256) not null, attr_name varchar(128) not null, attr_value varchar(256) not null, modify_time BIGINT not null, modified_by varchar(256) not null,PRIMARY KEY (ldap_entry_name, modify_time));
CREATE INDEX MRC_LDAP_ENTRY_HISTORY_I on MRC_LDAP_ENTRY_HISTORY (modify_time); 