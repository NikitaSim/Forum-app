SET ROLE forum_owner;
CREATE OR REPLACE FUNCTION forum.set_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at := clock_timestamp(); RETURN NEW; END; $$;
CREATE TRIGGER trg_threads_updated_at BEFORE UPDATE ON forum.threads
FOR EACH ROW EXECUTE FUNCTION forum.set_updated_at();
CREATE TRIGGER trg_posts_updated_at BEFORE UPDATE ON forum.posts
FOR EACH ROW EXECUTE FUNCTION forum.set_updated_at();
CREATE TRIGGER trg_comments_updated_at BEFORE UPDATE ON forum.comments
FOR EACH ROW EXECUTE FUNCTION forum.set_updated_at();

-- Пользовательская целостность: автор поста не может комментировать собственную запись.
CREATE OR REPLACE FUNCTION forum.check_comment_author()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE post_author UUID;
BEGIN
 SELECT author_id INTO post_author FROM forum.posts WHERE id = NEW.post_id;
 IF post_author IS NULL THEN
  RAISE EXCEPTION 'Post % does not exist', NEW.post_id USING ERRCODE = '23503';
 END IF;
 IF post_author = NEW.author_id THEN
  RAISE EXCEPTION 'A post author cannot comment on their own post' USING ERRCODE = '23514';
 END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER trg_comments_author_rule
BEFORE INSERT OR UPDATE OF post_id, author_id ON forum.comments
FOR EACH ROW EXECUTE FUNCTION forum.check_comment_author();

CREATE OR REPLACE FUNCTION audit.log_row_change()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, audit AS $$
DECLARE old_row JSONB; new_row JSONB; row_id UUID; actor UUID;
BEGIN
 actor := NULLIF(current_setting('app.user_id', true), '')::UUID;
 IF TG_OP = 'INSERT' THEN
  new_row := to_jsonb(NEW); row_id := (new_row ->> 'id')::UUID;
 ELSIF TG_OP = 'UPDATE' THEN
  old_row := to_jsonb(OLD); new_row := to_jsonb(NEW); row_id := (new_row ->> 'id')::UUID;
 ELSE
  old_row := to_jsonb(OLD); row_id := (old_row ->> 'id')::UUID;
 END IF;
 INSERT INTO audit.change_log(actor_id, action, table_name, record_id, old_data, new_data)
 VALUES(actor, TG_OP, TG_TABLE_SCHEMA || '.' || TG_TABLE_NAME, row_id, old_row, new_row);
 IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER trg_users_audit AFTER INSERT OR UPDATE OR DELETE ON forum.users
FOR EACH ROW EXECUTE FUNCTION audit.log_row_change();
CREATE TRIGGER trg_threads_audit AFTER INSERT OR UPDATE OR DELETE ON forum.threads
FOR EACH ROW EXECUTE FUNCTION audit.log_row_change();
CREATE TRIGGER trg_posts_audit AFTER INSERT OR UPDATE OR DELETE ON forum.posts
FOR EACH ROW EXECUTE FUNCTION audit.log_row_change();
CREATE TRIGGER trg_comments_audit AFTER INSERT OR UPDATE OR DELETE ON forum.comments
FOR EACH ROW EXECUTE FUNCTION audit.log_row_change();
CREATE TRIGGER trg_votes_audit AFTER INSERT OR UPDATE OR DELETE ON forum.votes
FOR EACH ROW EXECUTE FUNCTION audit.log_row_change();
CREATE TRIGGER trg_user_logins_audit AFTER INSERT OR UPDATE OR DELETE ON forum.user_logins
FOR EACH ROW EXECUTE FUNCTION audit.log_row_change();

CREATE OR REPLACE VIEW forum.v_thread_summary AS
SELECT t.id, t.title, t.author_id, u.username AS author_name, t.created_at, t.updated_at,
       count(p.id)::BIGINT AS post_count
FROM forum.threads t JOIN forum.users u ON u.id=t.author_id
LEFT JOIN forum.posts p ON p.thread_id=t.id GROUP BY t.id,u.username;

CREATE OR REPLACE VIEW forum.v_post_rating AS
SELECT p.id,p.thread_id,p.author_id,u.username AS author_name,p.content,p.created_at,
 count(v.id) FILTER(WHERE v.vote_type='UP')::BIGINT AS up_votes,
 count(v.id) FILTER(WHERE v.vote_type='DOWN')::BIGINT AS down_votes,
 (count(v.id) FILTER(WHERE v.vote_type='UP')-count(v.id) FILTER(WHERE v.vote_type='DOWN'))::BIGINT AS score
FROM forum.posts p JOIN forum.users u ON u.id=p.author_id
LEFT JOIN forum.votes v ON v.post_id=p.id GROUP BY p.id,u.username;

CREATE OR REPLACE FUNCTION forum.get_posts_by_period(
 p_from TIMESTAMPTZ,p_to TIMESTAMPTZ,p_thread_id UUID DEFAULT NULL
) RETURNS TABLE(post_id UUID,thread_id UUID,author_name VARCHAR,content TEXT,created_at TIMESTAMPTZ)
LANGUAGE sql STABLE AS $$
 SELECT p.id,p.thread_id,u.username,p.content,p.created_at
 FROM forum.posts p JOIN forum.users u ON u.id=p.author_id
 WHERE p.created_at>=p_from AND p.created_at<p_to
 AND (p_thread_id IS NULL OR p.thread_id=p_thread_id)
 ORDER BY p.created_at;
$$;
RESET ROLE;
