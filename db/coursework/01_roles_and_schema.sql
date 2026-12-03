-- Выполнять в БД forum_coursework от суперпользователя.
-- Замените демонстрационные пароли перед использованием.
CREATE ROLE forum_owner NOLOGIN;
CREATE ROLE forum_admin LOGIN PASSWORD 'CHANGE_ME_ADMIN' INHERIT BYPASSRLS;
CREATE ROLE forum_writer LOGIN PASSWORD 'CHANGE_ME_WRITER' INHERIT;
CREATE ROLE forum_reader LOGIN PASSWORD 'CHANGE_ME_READER' INHERIT;
GRANT forum_owner TO forum_admin;
ALTER DATABASE forum_coursework OWNER TO forum_owner;
GRANT CONNECT ON DATABASE forum_coursework TO forum_admin, forum_writer, forum_reader;
CREATE SCHEMA forum AUTHORIZATION forum_owner;
CREATE SCHEMA audit AUTHORIZATION forum_owner;
CREATE SCHEMA report AUTHORIZATION forum_owner;
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO PUBLIC;
GRANT USAGE ON SCHEMA forum, report TO forum_writer, forum_reader;
GRANT USAGE ON SCHEMA forum, report, audit TO forum_admin;
GRANT USAGE ON SCHEMA audit TO forum_admin;
ALTER ROLE forum_admin IN DATABASE forum_coursework SET search_path = forum, report, audit, public;
ALTER ROLE forum_writer IN DATABASE forum_coursework SET search_path = forum, report, public;
ALTER ROLE forum_reader IN DATABASE forum_coursework SET search_path = forum, report, public;
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;
