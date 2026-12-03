-- Набор запросов для демонстрации курсовой на защите.
-- Выполнять после развёртывания БД.

-- 1. Основные объекты и пример связей.
SELECT t.title,u.username AS thread_author,COUNT(DISTINCT p.id) AS posts_count,
       COUNT(DISTINCT c.id) AS comments_count
FROM forum.threads t
JOIN forum.users u ON u.id=t.author_id
LEFT JOIN forum.posts p ON p.thread_id=t.id
LEFT JOIN forum.comments c ON c.post_id=p.id
GROUP BY t.id,u.username
ORDER BY posts_count DESC
LIMIT 10;

-- 2. Аналитические представления.
SELECT * FROM forum.inactive_users ORDER BY days_since_registration DESC;
SELECT * FROM forum.last_user_logins ORDER BY last_login_time DESC;
SELECT * FROM forum.staff_last_logins ORDER BY failed_attempts DESC;
SELECT * FROM forum.dormant_users ORDER BY days_since_registration DESC;
SELECT * FROM forum.avg_actions_per_user_30d ORDER BY role;
SELECT * FROM forum.top5_active_users_7d ORDER BY rank_position;
SELECT * FROM forum.typical_login_time ORDER BY typical_login_hour;
SELECT * FROM forum.users_active_3_days_in_row ORDER BY streak_days DESC;
SELECT * FROM forum.login_frequency_by_weekday ORDER BY weekday_num;
SELECT * FROM forum.fastest_first_action ORDER BY rank_position;

-- 3. Функция выборки постов за период.
SELECT * FROM forum.get_posts_by_period(
 CURRENT_TIMESTAMP-INTERVAL '30 days',CURRENT_TIMESTAMP,NULL
);

-- 4. Пользовательская целостность: ожидается ошибка для автора поста.
-- Запускать отдельно, так как ошибка прервёт текущую транзакцию.
-- INSERT INTO forum.comments(post_id,author_id,content)
-- VALUES(md5('forum-post:1')::UUID,md5('forum-user:4')::UUID,'Self comment');

-- 5. Аудит.
SELECT action,table_name,record_id,changed_at
FROM audit.change_log ORDER BY changed_at DESC LIMIT 20;

-- 6. Отчётная витрина.
SELECT report.refresh_forum_activity_daily(CURRENT_DATE-30,CURRENT_DATE);
SELECT * FROM report.forum_activity_daily ORDER BY activity_date;

-- 7. Объём тестового набора.
SELECT 'users' AS entity,COUNT(*) AS rows_count FROM forum.users
UNION ALL SELECT 'threads',COUNT(*) FROM forum.threads
UNION ALL SELECT 'posts',COUNT(*) FROM forum.posts
UNION ALL SELECT 'comments',COUNT(*) FROM forum.comments
UNION ALL SELECT 'votes',COUNT(*) FROM forum.votes
UNION ALL SELECT 'user_logins',COUNT(*) FROM forum.user_logins
ORDER BY entity;
