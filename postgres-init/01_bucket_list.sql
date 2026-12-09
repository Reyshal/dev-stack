-- Runs only when the postgres_data volume is empty (first start).
-- others/bucket-list: an app role that owns its databases, so the app never connects as the superuser.
CREATE ROLE bucket_list WITH LOGIN PASSWORD 'bucket_list';
CREATE DATABASE bucket_list OWNER bucket_list;
CREATE DATABASE bucket_list_test OWNER bucket_list;
