\c mercury-activemq
CREATE TABLE public.activemq_acks (container varchar(250) NOT NULL,	sub_dest varchar(250) NULL,	client_id varchar(250) NOT NULL, sub_name varchar(250) NOT NULL, selector varchar(250) NULL, last_acked_id int8 NULL, priority int8 NOT NULL DEFAULT 5,	xid varchar(250) NULL, CONSTRAINT activemq_acks_pkey PRIMARY KEY (container, client_id, sub_name)) WITH (OIDS=FALSE) ;
CREATE INDEX activemq_acks_xidx ON activemq_acks USING btree (xid) ;

-- Permissions

ALTER TABLE public.activemq_acks OWNER TO mercury;


CREATE TABLE public.activemq_lock (id int8 NOT NULL, "time" int8 NULL, broker_name varchar(250) NULL, CONSTRAINT activemq_lock_pkey PRIMARY KEY (id)) WITH (OIDS=FALSE) ;

-- Permissions

ALTER TABLE public.activemq_lock OWNER TO mercury;
insert into public.activemq_lock values (1, null, null);

CREATE TABLE public.activemq_msgs (id int8 NOT NULL, container varchar(250) NOT NULL, msgid_prod varchar(250) NULL, msgid_seq int8 NULL, expiration int8 NULL, msg bytea NULL, priority int8 NULL, xid varchar(250) NULL, CONSTRAINT activemq_msgs_pkey PRIMARY KEY (id)) WITH (OIDS=FALSE) ;
CREATE INDEX activemq_msgs_cidx ON activemq_msgs USING btree (container) ;
CREATE INDEX activemq_msgs_eidx ON activemq_msgs USING btree (expiration) ;
CREATE INDEX activemq_msgs_midx ON activemq_msgs USING btree (msgid_prod, msgid_seq) ;
CREATE INDEX activemq_msgs_pidx ON activemq_msgs USING btree (priority) ;
CREATE INDEX activemq_msgs_xidx ON activemq_msgs USING btree (xid) ;

-- Permissions

ALTER TABLE public.activemq_msgs OWNER TO mercury;
