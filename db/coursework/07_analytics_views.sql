SET ROLE forum_owner;

-- Унифицированный поток пользовательской активности.
CREATE OR REPLACE VIEW forum.user_actions AS
SELECT t.author_id AS user_id, 'THREAD'::VARCHAR(16) AS action_type,
       t.id AS object_id, t.created_at AS action_time
FROM forum.threads t
UNION ALL
SELECT p.author_id, 'POST'::VARCHAR(16), p.id, p.created_at FROM forum.posts p
UNION ALL
SELECT c.author_id, 'COMMENT'::VARCHAR(16), c.id, c.created_at FROM forum.comments c;
COMMENT ON VIEW forum.user_actions IS
'Unified activity feed: thread creation, posts and comments';

-- 1. Пользователи, у которых нет ни одного успешного входа.
CREATE OR REPLACE VIEW forum.inactive_users AS
SELECT u.id AS user_id, u.username, u.email, u.role,
       u.created_at AS registered_at,
       CURRENT_DATE-u.created_at::DATE AS days_since_registration
FROM forum.users u
WHERE NOT EXISTS (
 SELECT 1 FROM forum.user_logins l
 WHERE l.user_id=u.id AND l.is_successful
);

-- 2. Последний успешный вход и общее количество успешных входов.
CREATE OR REPLACE VIEW forum.last_user_logins AS
SELECT ranked.user_id,ranked.username,ranked.role,
       ranked.login_time AS last_login_time,ranked.ip_address AS last_ip,
       ranked.total_logins,
       CURRENT_DATE-ranked.login_time::DATE AS days_since_last_login
FROM (
 SELECT u.id AS user_id,u.username,u.role,l.login_time,l.ip_address,
        ROW_NUMBER() OVER(PARTITION BY u.id ORDER BY l.login_time DESC,l.id DESC) AS rn,
        COUNT(*) OVER(PARTITION BY u.id) AS total_logins
 FROM forum.users u JOIN forum.user_logins l ON l.user_id=u.id
 WHERE l.is_successful
) ranked
WHERE ranked.rn=1;

-- 3. Последние входы сотрудников и число неуспешных попыток.
CREATE OR REPLACE VIEW forum.staff_last_logins AS
SELECT u.id AS user_id,u.username,u.role,
       (SELECT MAX(l.login_time) FROM forum.user_logins l
        WHERE l.user_id=u.id AND l.is_successful) AS last_login_time,
       (SELECT COUNT(*) FROM forum.user_logins l
        WHERE l.user_id=u.id AND NOT l.is_successful) AS failed_attempts
FROM forum.users u
WHERE u.role IN ('ADMIN','MODERATOR');

-- 4. Пользователи старше месяца без публикаций, тредов и комментариев.
CREATE OR REPLACE VIEW forum.dormant_users AS
SELECT u.id AS user_id,u.username,u.email,u.created_at AS registered_at,
       CURRENT_DATE-u.created_at::DATE AS days_since_registration,
       EXISTS(SELECT 1 FROM forum.user_logins l
              WHERE l.user_id=u.id AND l.is_successful) AS has_logged_in
FROM forum.users u
WHERE u.created_at < CURRENT_TIMESTAMP-INTERVAL '1 month'
  AND NOT EXISTS(SELECT 1 FROM forum.user_actions a WHERE a.user_id=u.id);

-- 5. Средняя активность по ролям и в целом за последние 30 дней.
CREATE OR REPLACE VIEW forum.avg_actions_per_user_30d AS
WITH per_user AS (
 SELECT u.id,u.role,COUNT(a.user_id) AS actions_cnt
 FROM forum.users u
 LEFT JOIN forum.user_actions a
   ON a.user_id=u.id AND a.action_time>=CURRENT_TIMESTAMP-INTERVAL '30 days'
 GROUP BY u.id,u.role
)
SELECT COALESCE(role,'ALL ROLES') AS role,
       COUNT(*) AS users_total,
       COUNT(*) FILTER(WHERE actions_cnt>0) AS users_active,
       SUM(actions_cnt) AS actions_total,
       ROUND(AVG(actions_cnt),2) AS avg_actions_per_user,
       ROUND(AVG(actions_cnt) FILTER(WHERE actions_cnt>0),2) AS avg_actions_per_active_user,
       MAX(actions_cnt) AS max_actions
FROM per_user
GROUP BY ROLLUP(role);

-- 6. Пять наиболее активных авторов за последние 7 дней.
CREATE OR REPLACE VIEW forum.top5_active_users_7d AS
SELECT RANK() OVER(ORDER BY COUNT(*) DESC) AS rank_position,
       u.id AS user_id,u.username,COUNT(*) AS actions_total,
       COUNT(*) FILTER(WHERE a.action_type='THREAD') AS threads_cnt,
       COUNT(*) FILTER(WHERE a.action_type='POST') AS posts_cnt,
       COUNT(*) FILTER(WHERE a.action_type='COMMENT') AS comments_cnt,
       (SELECT COUNT(*) FROM forum.votes v
        JOIN forum.posts p ON p.id=v.post_id
        WHERE p.author_id=u.id) AS votes_received
FROM forum.users u JOIN forum.user_actions a ON a.user_id=u.id
WHERE a.action_time>=CURRENT_TIMESTAMP-INTERVAL '7 days'
GROUP BY u.id,u.username
ORDER BY actions_total DESC,u.username
LIMIT 5;

-- 7. Типичный час входа для пользователей с тремя и более успешными входами.
CREATE OR REPLACE VIEW forum.typical_login_time AS
WITH login_hours AS (
 SELECT u.id AS user_id,u.username,COUNT(*) AS logins_cnt,
        ROUND(AVG(EXTRACT(HOUR FROM l.login_time)),1) AS avg_login_hour,
        MODE() WITHIN GROUP(ORDER BY EXTRACT(HOUR FROM l.login_time))::INT AS typical_login_hour
 FROM forum.users u JOIN forum.user_logins l ON l.user_id=u.id
 WHERE l.is_successful
 GROUP BY u.id,u.username
 HAVING COUNT(*)>=3
)
SELECT user_id,username,logins_cnt,avg_login_hour,typical_login_hour,
 CASE WHEN typical_login_hour BETWEEN 5 AND 11 THEN 'Morning'
      WHEN typical_login_hour BETWEEN 12 AND 17 THEN 'Day'
      WHEN typical_login_hour BETWEEN 18 AND 22 THEN 'Evening'
      ELSE 'Night' END AS day_part
FROM login_hours;

-- 8. Непрерывные серии дней, в которые пользователь входил или создавал контент.
CREATE OR REPLACE VIEW forum.users_active_3_days_in_row AS
WITH activity_days AS (
 SELECT user_id,action_time::DATE AS activity_day FROM forum.user_actions
 UNION
 SELECT user_id,login_time::DATE FROM forum.user_logins WHERE is_successful
), numbered AS (
 SELECT user_id,activity_day,
        activity_day-(ROW_NUMBER() OVER(PARTITION BY user_id ORDER BY activity_day))::INT AS grp
 FROM activity_days
)
SELECT u.id AS user_id,u.username,MIN(n.activity_day) AS streak_start,
       MAX(n.activity_day) AS streak_end,COUNT(*) AS streak_days
FROM numbered n JOIN forum.users u ON u.id=n.user_id
GROUP BY u.id,u.username,n.grp
HAVING COUNT(*)>=3;

-- 9. Распределение попыток входа по дням недели.
CREATE OR REPLACE VIEW forum.login_frequency_by_weekday AS
SELECT EXTRACT(ISODOW FROM l.login_time)::INT AS weekday_num,
 CASE EXTRACT(ISODOW FROM l.login_time)::INT
  WHEN 1 THEN 'Monday' WHEN 2 THEN 'Tuesday' WHEN 3 THEN 'Wednesday'
  WHEN 4 THEN 'Thursday' WHEN 5 THEN 'Friday' WHEN 6 THEN 'Saturday'
  ELSE 'Sunday' END AS weekday_name,
 COUNT(*) AS logins_total,
 COUNT(*) FILTER(WHERE l.is_successful) AS logins_successful,
 COUNT(*) FILTER(WHERE NOT l.is_successful) AS logins_failed,
 COUNT(DISTINCT l.user_id) AS unique_users,
 ROUND(100.0*COUNT(*)/NULLIF(SUM(COUNT(*)) OVER(),0),1) AS share_percent
FROM forum.user_logins l
GROUP BY EXTRACT(ISODOW FROM l.login_time);

-- 10. Десять пользователей, быстрее всего совершивших первое действие после регистрации.
CREATE OR REPLACE VIEW forum.fastest_first_action AS
SELECT RANK() OVER(ORDER BY fa.first_action_time-u.created_at) AS rank_position,
       u.id AS user_id,u.username,u.created_at AS registered_at,
       fa.first_action_time,fa.first_action_time-u.created_at AS time_to_first_action,
       ROUND(EXTRACT(EPOCH FROM(fa.first_action_time-u.created_at))/3600,1) AS hours_to_first_action
FROM forum.users u
JOIN (
 SELECT user_id,MIN(action_time) AS first_action_time
 FROM forum.user_actions GROUP BY user_id
) fa ON fa.user_id=u.id
WHERE fa.first_action_time>=u.created_at
ORDER BY time_to_first_action
LIMIT 10;

COMMENT ON VIEW forum.inactive_users IS 'Registered users without successful logins';
COMMENT ON VIEW forum.last_user_logins IS 'Last successful login and login count per user';
COMMENT ON VIEW forum.staff_last_logins IS 'Last login and failed attempts for staff';
COMMENT ON VIEW forum.dormant_users IS 'Users registered over one month ago without content activity';
COMMENT ON VIEW forum.avg_actions_per_user_30d IS 'Engagement by role over the last 30 days';
COMMENT ON VIEW forum.top5_active_users_7d IS 'Top five users by content activity over the last seven days';
COMMENT ON VIEW forum.typical_login_time IS 'Typical login hour for users with at least three successful logins';
COMMENT ON VIEW forum.users_active_3_days_in_row IS 'Consecutive activity streaks of at least three days';
COMMENT ON VIEW forum.login_frequency_by_weekday IS 'Login distribution by weekday';
COMMENT ON VIEW forum.fastest_first_action IS 'Fastest first content action after registration';

GRANT SELECT ON ALL TABLES IN SCHEMA forum TO forum_reader,forum_writer;
REVOKE ALL ON forum.user_logins FROM forum_reader;
RESET ROLE;
