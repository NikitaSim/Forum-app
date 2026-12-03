SET ROLE forum_owner;

-- Базовые права. Администратор имеет BYPASSRLS, но не используется приложением.
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA forum,audit TO forum_admin;
GRANT SELECT,INSERT,UPDATE,DELETE ON ALL TABLES IN SCHEMA forum TO forum_writer;
GRANT SELECT ON ALL TABLES IN SCHEMA forum TO forum_reader;
REVOKE ALL ON forum.user_logins FROM forum_reader;
GRANT SELECT ON audit.change_log TO forum_admin;
GRANT SELECT,INSERT,UPDATE,DELETE ON audit.change_log TO forum_admin;
REVOKE ALL ON ALL TABLES IN SCHEMA audit FROM PUBLIC,forum_writer,forum_reader;

-- Обычный пользователь не может менять роль или удалять учётные записи.
REVOKE UPDATE,DELETE ON forum.users FROM forum_writer;
GRANT UPDATE(username,email,password_hash) ON forum.users TO forum_writer;
GRANT INSERT(id,username,email,password_hash,role) ON forum.users TO forum_writer;

ALTER TABLE forum.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE forum.threads ENABLE ROW LEVEL SECURITY;
ALTER TABLE forum.posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE forum.comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE forum.votes ENABLE ROW LEVEL SECURITY;
ALTER TABLE forum.user_logins ENABLE ROW LEVEL SECURITY;
REVOKE UPDATE,DELETE ON forum.user_logins FROM forum_writer;

-- Контекст задаётся доверенным backend в той же транзакции после проверки JWT.
-- Чтение контента разрешено всем, изменение — только владельцу строки.
CREATE POLICY users_read_all ON forum.users FOR SELECT TO forum_writer,forum_reader USING(true);
CREATE POLICY users_register ON forum.users FOR INSERT TO forum_writer
WITH CHECK(role='USER');
CREATE POLICY users_update_self ON forum.users FOR UPDATE TO forum_writer
USING(id=NULLIF(current_setting('app.user_id',true),'')::UUID)
WITH CHECK(id=NULLIF(current_setting('app.user_id',true),'')::UUID AND role IN ('USER','MODERATOR','ADMIN'));

CREATE POLICY threads_read_all ON forum.threads FOR SELECT TO forum_writer,forum_reader USING(true);
CREATE POLICY threads_insert_self ON forum.threads FOR INSERT TO forum_writer
WITH CHECK(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID);
CREATE POLICY threads_update_self ON forum.threads FOR UPDATE TO forum_writer
USING(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID)
WITH CHECK(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID);
CREATE POLICY threads_delete_self ON forum.threads FOR DELETE TO forum_writer
USING(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID);

CREATE POLICY posts_read_all ON forum.posts FOR SELECT TO forum_writer,forum_reader USING(true);
CREATE POLICY posts_insert_self ON forum.posts FOR INSERT TO forum_writer
WITH CHECK(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID);
CREATE POLICY posts_update_self ON forum.posts FOR UPDATE TO forum_writer
USING(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID)
WITH CHECK(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID);
CREATE POLICY posts_delete_self ON forum.posts FOR DELETE TO forum_writer
USING(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID);

CREATE POLICY comments_read_all ON forum.comments FOR SELECT TO forum_writer,forum_reader USING(true);
CREATE POLICY comments_insert_self ON forum.comments FOR INSERT TO forum_writer
WITH CHECK(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID);
CREATE POLICY comments_update_self ON forum.comments FOR UPDATE TO forum_writer
USING(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID)
WITH CHECK(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID);
CREATE POLICY comments_delete_self ON forum.comments FOR DELETE TO forum_writer
USING(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID);

CREATE POLICY votes_read_all ON forum.votes FOR SELECT TO forum_writer,forum_reader USING(true);
CREATE POLICY votes_insert_self ON forum.votes FOR INSERT TO forum_writer
WITH CHECK(user_id=NULLIF(current_setting('app.user_id',true),'')::UUID);
CREATE POLICY votes_update_self ON forum.votes FOR UPDATE TO forum_writer
USING(user_id=NULLIF(current_setting('app.user_id',true),'')::UUID)
WITH CHECK(user_id=NULLIF(current_setting('app.user_id',true),'')::UUID);
CREATE POLICY votes_delete_self ON forum.votes FOR DELETE TO forum_writer
USING(user_id=NULLIF(current_setting('app.user_id',true),'')::UUID);

CREATE POLICY logins_read_self ON forum.user_logins FOR SELECT TO forum_writer
USING(user_id=NULLIF(current_setting('app.user_id',true),'')::UUID);
CREATE POLICY logins_insert_self ON forum.user_logins FOR INSERT TO forum_writer
WITH CHECK(user_id=NULLIF(current_setting('app.user_id',true),'')::UUID);

-- Метаданные схемы и чтение справочников.
GRANT USAGE ON SCHEMA forum,report TO forum_writer,forum_reader;
GRANT SELECT ON ALL TABLES IN SCHEMA forum TO forum_reader;
GRANT SELECT ON ALL TABLES IN SCHEMA report TO forum_reader,forum_writer;
ALTER DEFAULT PRIVILEGES FOR ROLE forum_owner IN SCHEMA forum GRANT SELECT ON TABLES TO forum_reader;
ALTER DEFAULT PRIVILEGES FOR ROLE forum_owner IN SCHEMA forum GRANT SELECT,INSERT,UPDATE,DELETE ON TABLES TO forum_writer;
ALTER DEFAULT PRIVILEGES FOR ROLE forum_owner IN SCHEMA audit REVOKE ALL ON TABLES FROM PUBLIC;
RESET ROLE;
