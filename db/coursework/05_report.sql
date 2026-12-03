SET ROLE forum_owner;
CREATE TABLE report.forum_activity_daily(
 activity_date DATE PRIMARY KEY,
 thread_count BIGINT NOT NULL DEFAULT 0,
 post_count BIGINT NOT NULL DEFAULT 0,
 comment_count BIGINT NOT NULL DEFAULT 0,
 vote_count BIGINT NOT NULL DEFAULT 0,
 active_users BIGINT NOT NULL DEFAULT 0,
 refreshed_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE OR REPLACE FUNCTION report.refresh_forum_activity_daily(p_from DATE,p_to DATE)
RETURNS BIGINT LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, report, forum AS $$
DECLARE affected BIGINT;
BEGIN
 IF p_from IS NULL OR p_to IS NULL OR p_from>p_to THEN
  RAISE EXCEPTION 'Invalid report period: % - %',p_from,p_to USING ERRCODE='22007';
 END IF;
 DELETE FROM report.forum_activity_daily WHERE activity_date BETWEEN p_from AND p_to;
 INSERT INTO report.forum_activity_daily(activity_date,thread_count,post_count,comment_count,vote_count,active_users,refreshed_at)
 SELECT d::DATE,
  (SELECT count(*) FROM forum.threads t WHERE t.created_at>=d AND t.created_at<d+INTERVAL '1 day'),
  (SELECT count(*) FROM forum.posts p WHERE p.created_at>=d AND p.created_at<d+INTERVAL '1 day'),
  (SELECT count(*) FROM forum.comments c WHERE c.created_at>=d AND c.created_at<d+INTERVAL '1 day'),
  (SELECT count(*) FROM forum.votes v WHERE v.created_at>=d AND v.created_at<d+INTERVAL '1 day'),
  (SELECT count(DISTINCT actor_id) FROM (
   SELECT author_id actor_id FROM forum.threads WHERE created_at>=d AND created_at<d+INTERVAL '1 day'
   UNION SELECT author_id FROM forum.posts WHERE created_at>=d AND created_at<d+INTERVAL '1 day'
   UNION SELECT author_id FROM forum.comments WHERE created_at>=d AND created_at<d+INTERVAL '1 day'
   UNION SELECT user_id FROM forum.votes WHERE created_at>=d AND created_at<d+INTERVAL '1 day'
  ) activity),now()
 FROM generate_series(p_from::TIMESTAMP,p_to::TIMESTAMP,INTERVAL '1 day') d
 ON CONFLICT(activity_date) DO UPDATE SET
  thread_count=EXCLUDED.thread_count,post_count=EXCLUDED.post_count,
  comment_count=EXCLUDED.comment_count,vote_count=EXCLUDED.vote_count,
  active_users=EXCLUDED.active_users,refreshed_at=now();
 GET DIAGNOSTICS affected=ROW_COUNT;
 RETURN affected;
END; $$;
GRANT SELECT ON report.forum_activity_daily TO forum_reader,forum_writer;
GRANT ALL PRIVILEGES ON report.forum_activity_daily TO forum_admin;
REVOKE ALL ON FUNCTION report.refresh_forum_activity_daily(DATE,DATE) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION report.refresh_forum_activity_daily(DATE,DATE) TO forum_writer,forum_admin;
RESET ROLE;
-- Пример: SELECT report.refresh_forum_activity_daily(CURRENT_DATE-30,CURRENT_DATE);
