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
;