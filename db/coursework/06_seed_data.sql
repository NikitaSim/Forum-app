-- Демонстрационные данные форума. Все UUID детерминированы для удобства повторных запросов.
-- Скрипт рассчитан на чистую БД после выполнения DDL и триггеров.
SET ROLE forum_owner;

INSERT INTO forum.users(id,username,email,password_hash,role,created_at)
SELECT md5('forum-user:'||p.username)::UUID,
       p.username,p.username||'@example.test',
       '$2a$10$N9qo8uLOickgx2ZMRZoMyeIjZAgcfl7p92ldGxad68LJZdL17lhWy',
       p.role,CURRENT_TIMESTAMP-make_interval(days=>p.age_days)
FROM (VALUES
 ('admin','ADMIN',120),('moderator_anna','MODERATOR',110),('moderator_igor','MODERATOR',100),
 ('alex_dev','USER',95),('maria','USER',90),('ivan','USER',85),('olga','USER',80),
 ('sergey','USER',75),('dmitry','USER',70),('elena','USER',65),
 ('petr','USER',60),('kate','USER',55),('anton','USER',50),('nikita','USER',45),
 ('irina','USER',40),('maxim','USER',35),('sofia','USER',30),('andrey','USER',25),
 ('natalia','USER',20),('roman','USER',15),('oleg','USER',95),
 ('newbie','USER',2),('vera','USER',70),('denis','USER',45),('polina','USER',8)
) AS p(username,role,age_days);

INSERT INTO forum.tags(id,name) VALUES
(md5('forum-tag:postgresql')::UUID,'postgresql'),
(md5('forum-tag:java')::UUID,'java'),
(md5('forum-tag:spring')::UUID,'spring'),
(md5('forum-tag:backend')::UUID,'backend'),
(md5('forum-tag:sql')::UUID,'sql'),
(md5('forum-tag:performance')::UUID,'performance'),
(md5('forum-tag:security')::UUID,'security'),
(md5('forum-tag:docker')::UUID,'docker'),
(md5('forum-tag:testing')::UUID,'testing'),
(md5('forum-tag:architecture')::UUID,'architecture'),
(md5('forum-tag:career')::UUID,'career'),
(md5('forum-tag:devops')::UUID,'devops');

-- 36 тематических тредов. Дата публикации не может предшествовать регистрации автора.
WITH thread_seed AS (
 SELECT g,
        (ARRAY['admin','moderator_anna','moderator_igor','alex_dev','maria','ivan','olga','sergey','dmitry','elena','petr','kate','anton','nikita','irina','maxim','sofia','andrey','natalia','roman'])[ ((g-1)%20)+1] AS author_name,
        (ARRAY[
         'Как ускорить сложный запрос с несколькими JOIN?',
         'Опыт миграции проекта на PostgreSQL',
         'Как правильно организовать слои Spring Boot?',
         'Стоит ли использовать UUID в качестве primary key?',
         'Разбираемся с индексами B-tree и GIN',
         'Практика написания интеграционных тестов',
         'Как настроить Docker Compose для разработки?',
         'Обсуждение транзакций и уровней изоляции',
         'Безопасное хранение паролей и JWT',
         'Как проектировать REST API для большого проекта?',
         'Оптимизация N+1 запросов в Hibernate',
         'Первые шаги в backend-разработке'
        ])[((g-1)%12)+1] AS title,
        CURRENT_TIMESTAMP-make_interval(days=>((g*7)%48)+5,hours=>((g*3)%23)) AS proposed_created_at
 FROM generate_series(1,36) AS g
)
INSERT INTO forum.threads(id,author_id,title,created_at,updated_at)
SELECT md5('forum-thread:'||s.g)::UUID,u.id,s.title,
       GREATEST(s.proposed_created_at,u.created_at+INTERVAL '1 day'),
       GREATEST(s.proposed_created_at,u.created_at+INTERVAL '1 day')+INTERVAL '2 hours'
FROM thread_seed s JOIN forum.users u ON u.username=s.author_name;

INSERT INTO forum.thread_tags(thread_id,tag_id)
SELECT md5('forum-thread:'||g)::UUID,
       md5('forum-tag:'||(ARRAY['postgresql','java','spring','backend','sql','performance','security','docker','testing','architecture','career','devops'])[ ((g-1)%12)+1])::UUID
FROM generate_series(1,36) g
UNION ALL
SELECT md5('forum-thread:'||g)::UUID,
       md5('forum-tag:'||(ARRAY['performance','testing','sql','security','architecture','devops','backend','postgresql','career','docker','spring','java'])[ ((g+4-1)%12)+1])::UUID
FROM generate_series(1,36) g;

-- 150 содержательных ответов; каждый пост создан после своего треда.
WITH post_seed AS (
 SELECT g,((g-1)%36)+1 AS thread_no,
        (ARRAY['admin','moderator_anna','moderator_igor','alex_dev','maria','ivan','olga','sergey','dmitry','elena','petr','kate','anton','nikita','irina','maxim','sofia','andrey','natalia','roman'])[ ((g*7)%20)+1] AS author_name,
        (ARRAY[
         'Я бы начал с EXPLAIN (ANALYZE, BUFFERS): сначала нужно понять, где именно тратится время. После этого уже выбирать индекс или переписывать запрос.',
         'В нашем проекте помог составной индекс по внешнему ключу и дате создания. Важно проверять селективность, иначе планировщик может предпочесть последовательное сканирование.',
         'Для такого сценария лучше вынести бизнес-логику в сервисный слой, а транзакционную границу держать на публичном методе сервиса.',
         'UUID удобен для распределённой генерации идентификаторов и не раскрывает последовательность записей. В PostgreSQL стоит учитывать размер индекса и случайность вставок.',
         'Не стоит добавлять индекс на каждую колонку: он ускоряет чтение, но увеличивает стоимость INSERT, UPDATE и DELETE.',
         'Для интеграционных тестов я бы использовал Testcontainers, чтобы тесты запускались на настоящем PostgreSQL, а не на H2 с отличающимся SQL.',
         'В Docker Compose удобно вынести настройки подключения в environment и добавить healthcheck для базы данных.',
         'При READ COMMITTED каждый оператор видит новый снимок данных. Для более строгих сценариев стоит оценить REPEATABLE READ и SERIALIZABLE.',
         'Пароли нужно хранить только в виде адаптивного хеша, например BCrypt. Секрет подписи JWT нельзя помещать в репозиторий.',
         'В REST API полезно возвращать корректные HTTP-коды, единый формат ошибок и валидировать входные DTO на границе приложения.'
        ])[((g-1)%10)+1] AS content
 FROM generate_series(1,150) AS g
)
INSERT INTO forum.posts(id,thread_id,author_id,content,created_at,updated_at)
SELECT md5('forum-post:'||s.g)::UUID,t.id,u.id,s.content,
       GREATEST(t.created_at+make_interval(hours=>((s.g*5)%48)),u.created_at+INTERVAL '1 day'),
       GREATEST(t.created_at+make_interval(hours=>((s.g*5)%48)),u.created_at+INTERVAL '1 day')+INTERVAL '30 minutes'
FROM post_seed s
JOIN forum.threads t ON t.id=md5('forum-thread:'||s.thread_no)::UUID
JOIN forum.users u ON u.username=s.author_name;

-- 300 комментариев; автор каждого комментария отличается от автора исходного поста.
INSERT INTO forum.comments(id,post_id,author_id,content,created_at,updated_at)
SELECT md5('forum-comment:'||g)::UUID,
       p.id,
       commenter.id,
       (ARRAY[
        'Хорошее замечание, проверю этот вариант на реальном плане выполнения.',
        'Согласен. Ещё стоит добавить тест на граничные значения и пустой результат.',
        'У нас была похожая проблема, помогло разделение запроса на две более простые выборки.',
        'Спасибо за пример! Теперь стало понятнее, почему планировщик выбирает такой индекс.',
        'Я бы дополнительно проверил поведение при параллельных запросах и откате транзакции.',
        'Полезно было бы добавить небольшой benchmark и сравнить оба подхода.'
       ])[((g-1)%6)+1],
       GREATEST(p.created_at+make_interval(hours=>((g*5)%48)),commenter.created_at+INTERVAL '1 minute'),
       GREATEST(p.created_at+make_interval(hours=>((g*5)%48)),commenter.created_at+INTERVAL '1 minute')
FROM generate_series(1,300) AS g
CROSS JOIN LATERAL (SELECT ((g-1)/2)+1 AS post_no) seq
JOIN forum.posts p ON p.id=md5('forum-post:'||seq.post_no)::UUID
JOIN forum.users post_author ON post_author.id=p.author_id
JOIN forum.users commenter ON commenter.username=(
 SELECT usernames[(((seq.post_no*7)%20)+step_no-1)%20+1]
 FROM (SELECT ARRAY['admin','moderator_anna','moderator_igor','alex_dev','maria','ivan','olga','sergey','dmitry','elena','petr','kate','anton','nikita','irina','maxim','sofia','andrey','natalia','roman'] AS usernames,
              CASE WHEN g%2=0 THEN 2 ELSE 6 END AS step_no) choices
);

-- По пять голосов на пост, без голосов автора за собственную публикацию.
INSERT INTO forum.votes(id,user_id,post_id,vote_type,created_at)
SELECT md5('forum-vote:'||p.post_no||':'||v.voter_no)::UUID,
       voter.id,post.id,
       CASE WHEN (p.post_no+v.voter_no)%5=0 THEN 'DOWN' ELSE 'UP' END,
       GREATEST(post.created_at+make_interval(hours=>((p.post_no*v.voter_no)%48)),voter.created_at+INTERVAL '1 minute')
FROM generate_series(1,150) AS p(post_no)
CROSS JOIN generate_series(1,5) AS v(voter_no)
JOIN forum.posts post ON post.id=md5('forum-post:'||p.post_no)::UUID
JOIN forum.users author ON author.id=post.author_id
JOIN forum.users voter ON voter.username=(
 SELECT usernames[(((p.post_no*7)%20)+v.voter_no)%20+1]
 FROM (SELECT ARRAY['admin','moderator_anna','moderator_igor','alex_dev','maria','ivan','olga','sergey','dmitry','elena','petr','kate','anton','nikita','irina','maxim','sofia','andrey','natalia','roman'] AS usernames) choices
);

-- 300 попыток входа для 20 активных участников: успешные и неуспешные.
INSERT INTO forum.user_logins(id,user_id,login_time,is_successful,ip_address,user_agent)
SELECT md5('forum-login:'||g)::UUID,
       u.id,
       GREATEST(CURRENT_TIMESTAMP-make_interval(days=>((g*13)%58),hours=>((g*7)%24)),
                u.created_at+INTERVAL '1 day'),
       (g%17<>0),
       ('192.0.2.'||(((g-1)%200)+1))::INET,
       'ForumApp/1.0 (seed data)'
FROM generate_series(1,300) AS g
JOIN forum.users u ON u.username=(ARRAY['admin','moderator_anna','moderator_igor','alex_dev','maria','ivan','olga','sergey','dmitry','elena','petr','kate','anton','nikita','irina','maxim','sofia','andrey','natalia','roman'])[ ((g-1)%20)+1];

-- Гарантированная 20-дневная серия успешных входов для olga.
INSERT INTO forum.user_logins(id,user_id,login_time,is_successful,ip_address,user_agent)
SELECT md5('forum-login-olga-streak:'||g)::UUID,
       md5('forum-user:olga')::UUID,
       ((CURRENT_DATE-g)::DATE+TIME '08:15:00')::TIMESTAMPTZ,
       TRUE,'198.51.100.27'::INET,'ForumApp/1.0 (seed data)'
FROM generate_series(0,19) AS g;

-- Пользователи oleg, newbie, vera, denis и polina намеренно не входят в систему;
-- последние пять аккаунтов также не создают контент. Это позволяет проверить inactive/dormant views.
RESET ROLE;
