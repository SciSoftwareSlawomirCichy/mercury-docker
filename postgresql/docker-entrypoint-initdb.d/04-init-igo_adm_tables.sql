\c mercury-db
DROP TABLE IF EXISTS public.igo_adm_roles;
CREATE TABLE public.igo_adm_roles (
	name varchar(255) NOT NULL,
	description varchar(255) NULL,
	CONSTRAINT igo_adm_roles_pkey PRIMARY KEY (name)
);

INSERT INTO public.igo_adm_roles ("name",description) VALUES 
('mrc-admin','Admin role benerated by docker')
,('mrc-user','User role benerated by docker')
;

DROP TABLE IF EXISTS public.igo_adm_users;
CREATE TABLE public.igo_adm_users (
	id int8 NOT NULL,
	fullname varchar(255) NULL,
	is_active bool NULL,
	is_technical bool NULL,
	locale varchar(255) NULL,
	time_zone varchar(255) NULL,
	username varchar(255) NOT NULL,
	CONSTRAINT igo_adm_users_pkey PRIMARY KEY (id),
	CONSTRAINT igo_adm_users_username_indx UNIQUE (username)
);

INSERT INTO public.igo_adm_users (id,fullname,is_active,is_technical,locale,time_zone,username) VALUES 
(0,'sysmercury',true,false,'en_PL','Europe/Warsaw','sysmercury')
,(-1,'lu2hgdb-load',true,true,'en_PL','Europe/Warsaw','lu2hgdb')
,(-2,'Domyślny administrator systemowy',true,false,'en_PL','Europe/Warsaw','admin')
;

DROP TABLE IF EXISTS public.igo_da_typeparameterroles;
CREATE TABLE public.igo_da_typeparameterroles (
	id int8 NOT NULL,
	create_date timestamp NULL,
	modify_date timestamp NULL,
	modify_comment varchar(255) NULL,
	param_name varchar(255) NULL,
	privilege varchar(255) NULL,
	"version" varchar(255) NULL,
	ae_type_code varchar(255) NOT NULL,
	created_by int8 NOT NULL,
	modified_by int8 NOT NULL,
	role_name varchar(255) NOT NULL,
	CONSTRAINT igo_da_typeparameterroles_pkey PRIMARY KEY (id),
	CONSTRAINT igo_da_typeroles_unique_indx UNIQUE (ae_type_code, param_name, role_name)
);
CREATE INDEX igo_da_typeroles_cdate_indx ON public.igo_da_typeparameterroles USING btree (create_date);
CREATE INDEX igo_da_typeroles_cuser_indx ON public.igo_da_typeparameterroles USING btree (created_by);
CREATE INDEX igo_da_typeroles_pname_fk ON public.igo_da_typeparameterroles USING btree (param_name);
CREATE INDEX igo_da_typeroles_role_fk ON public.igo_da_typeparameterroles USING btree (role_name);
CREATE INDEX igo_da_typeroles_tcode_fk ON public.igo_da_typeparameterroles USING btree (ae_type_code);
-- public.igo_da_typeparameterroles foreign keys
ALTER TABLE public.igo_da_typeparameterroles ADD CONSTRAINT fk60r0u68ikpwlkkep1g967u7rk FOREIGN KEY (role_name) REFERENCES public.igo_adm_roles("name");
ALTER TABLE public.igo_da_typeparameterroles ADD CONSTRAINT fk9b90qtucqny8d21rgsdvtsbx5 FOREIGN KEY (created_by) REFERENCES public.igo_adm_users(id);
ALTER TABLE public.igo_da_typeparameterroles ADD CONSTRAINT fk9dyo28ls0es1cdam2m72j7elb FOREIGN KEY (modified_by) REFERENCES public.igo_adm_users(id);

INSERT INTO public.igo_da_typeparameterroles
(id, create_date, modify_date, modify_comment, param_name, privilege, "version", ae_type_code, created_by, modified_by, role_name)
VALUES(1, '2013-01-01 00:00:00.000', '2013-02-01 00:00:00.000', NULL, '*', 'RW', '5a4884b7-f4f5-4840-965c-5764ab1e89c2', '*', 0, 0, 'mrc-user')
;
INSERT INTO public.igo_da_typeparameterroles
(id, create_date, modify_date, modify_comment, param_name, privilege, "version", ae_type_code, created_by, modified_by, role_name)
VALUES(2, '2013-01-01 00:00:00.000', '2013-02-01 00:00:00.000', NULL, '*', 'RO', '4720b4d6-d3c3-4858-a9cd-12e5b08b05d8', '*', 0, 0, 'mrc-admin')
;
