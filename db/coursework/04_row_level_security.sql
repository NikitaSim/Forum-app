SET ROLE forum_owner;
GRANT SELECT,INSERT,UPDATE,DELETE ON ALL TABLES IN SCHEMA forum TO forum_writer;
GRANT SELECT ON ALL TABLES IN SCHEMA forum TO forum_reader;
GRANT SELECT ON audit.change_log TO forum_admin;
GRANT USAGE,SELECT ON ALL SEQUENCES IN SCHEMA forum TO forum_writer;
REVOKE ALL ON ALL TABLES IN SCHEMA audit FROM PUBLIC,forum_writer,forum_reader;

ALTER TABLE forum.threads ENABLE ROW LEVEL SECURITY;
ALTER TABLE forum.threads FORCE ROW LEVEL SECURITY;
ALTER TABLE forum.posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE forum.posts FORCE ROW LEVEL SECURITY;
ALTER TABLE forum.comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE forum.comments FORCE ROW LEVEL SECURITY;
ALTER TABLE forum.votes ENABLE ROW LEVEL SECURITY;
ALTER TABLE forum.votes FORCE ROW LEVEL SECURITY;

-- Приложение устанавливает SET LOCAL app.user_id = '<UUID>' после проверки JWT в транзакции.
CREATE POLICY threads_owner_policy ON forum.threads FOR ALL TO forum_writer
USING(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID)
WITH CHECK(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID);
CREATE POLICY posts_owner_policy ON forum.posts FOR ALL TO forum_writer
USING(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID)
WITH CHECK(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID);
CREATE POLICY comments_owner_policy ON forum.comments FOR ALL TO forum_writer
USING(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID)
WITH CHECK(author_id=NULLIF(current_setting('app.user_id',true),'')::UUID);
CREATE POLICY votes_owner_policy ON forum.votes FOR ALL TO forum_writer
USING(user_id=NULLIF(current_setting('app.user_id',true),'')::UUID)
WITH CHECK(user_id=NULLIF(current_setting('app.user_id',true),'')::UUID);

ALTER DEFAULT PRIVILEGES FOR ROLE forum_owner IN SCHEMA forum GRANT SELECT ON TABLES TO forum_reader;
ALTER DEFAULT PRIVILEGES FOR ROLE forum_owner IN SCHEMA forum GRANT SELECT,INSERT,UPDATE,DELETE ON TABLES TO forum_writer;
ALTER DEFAULT PRIVILEGES FOR ROLE forum_owner IN SCHEMA audit REVOKE ALL ON TABLES FROM PUBLIC;
RESET ROLE;
