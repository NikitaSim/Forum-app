# Курсовая работа: PostgreSQL для Forum App

SQL-часть курсовой вынесена в отдельную базу forum_coursework. Объекты размещаются не в public, а в трёх отдельных схемах: forum (основные данные), audit (журналирование), report (отчёт).

> Важно: это самостоятельная учебная схема PostgreSQL. Java/JPA-модель ветки Lab_3 пока использует Long и исходную схему таблиц. Эти SQL-файлы не являются миграцией действующей схемы приложения. Для переключения самого приложения на UUID потребуется синхронно изменить типы ID в сущностях, DTO, репозиториях, контроллерах и конфигурации подключения.

## Порядок запуска

Подключитесь суперпользователем PostgreSQL.

1. Выполните 00_create_database.sql в БД postgres.
2. Подключитесь к forum_coursework.
3. Выполните по порядку файлы 01-06:

- 01_roles_and_schema.sql
- 02_tables_constraints_indexes.sql
- 03_functions_views_triggers.sql
- 04_row_level_security.sql
- 05_report.sql
- 06_seed_data.sql

Пример:

```bash
psql -U postgres -d postgres -f db/coursework/00_create_database.sql
psql -U postgres -d forum_coursework -f db/coursework/01_roles_and_schema.sql
```

Повторите вторую команду для файлов 02-06. Перед запуском замените демонстрационные пароли ролей в 01_roles_and_schema.sql. Скрипты предназначены для первоначального развёртывания, а не для повторного запуска поверх существующей схемы.

## Реализованные объекты

- 7 нормализованных таблиц: users, threads, tags, thread_tags, posts, comments, votes.
- UUID для всех первичных и внешних ключей.
- PK, FK, UNIQUE, CHECK, NOT NULL и индексы.
- Представления forum.v_thread_summary и forum.v_post_rating.
- Функция forum.get_posts_by_period(from, to, thread_id).
- Триггеры автоматического обновления updated_at.
- Триггер пользовательской целостности: автор поста не может комментировать собственный пост.
- Аудит INSERT/UPDATE/DELETE в отдельной схеме audit.
- Денормализованная таблица report.forum_activity_daily и функция её пересчёта.
- Роли forum_admin, forum_writer и forum_reader.
- RLS для ограничения строк, доступных forum_writer.

## Сценарии демонстрации на защите

### 1. Список таблиц и представлений

```sql
SELECT schemaname, tablename FROM pg_tables
WHERE schemaname IN ('forum','audit','report') ORDER BY schemaname,tablename;

SELECT table_schema,table_name FROM information_schema.views
WHERE table_schema='forum';
```

### 2. Функция выборки за период

```sql
SELECT * FROM forum.get_posts_by_period(now()-interval '30 days',now(),NULL);
```

### 3. Проверка пользовательской целостности

Запрос должен завершиться ошибкой: автор поста пытается оставить комментарий к собственной публикации.

```sql
INSERT INTO forum.comments(post_id,author_id,content) VALUES
('40000000-0000-4000-8000-000000000001',
 '10000000-0000-4000-8000-000000000002','Сам себе комментарий');
```

### 4. Работа аудита

```sql
UPDATE forum.posts SET content=content || ' Дополнение.'
WHERE id='40000000-0000-4000-8000-000000000001';
SELECT action,table_name,record_id,changed_at FROM audit.change_log
ORDER BY changed_at DESC;
```

### 5. Формирование отчёта

```sql
SELECT report.refresh_forum_activity_daily(CURRENT_DATE-30,CURRENT_DATE);
SELECT * FROM report.forum_activity_daily ORDER BY activity_date;
```

### 6. Проверка RLS

Подключитесь как forum_writer. В каждой транзакции приложение должно устанавливать контекст проверенного пользователя после валидации JWT:

```sql
BEGIN;
SET LOCAL app.user_id='10000000-0000-4000-8000-000000000002';
SELECT id,title,author_id FROM forum.threads;
ROLLBACK;
```

В результате будут доступны только строки этого пользователя. Без app.user_id writer не увидит чужие строки и не сможет вставить запись от чужого имени. Важно: настройка app.user_id должна выполняться доверенным серверным приложением в транзакции, а не приниматься напрямую от клиента.

### 7. Проверка привилегий

```sql
\\du
\\dp forum.*
\\dp audit.*
```

forum_reader имеет только чтение; forum_writer может изменять данные в пределах RLS; forum_admin предназначена для администрирования и имеет BYPASSRLS.