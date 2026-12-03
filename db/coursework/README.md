# Курсовая работа: PostgreSQL для Forum App

SQL-часть курсовой разворачивается в отдельной БД `forum_coursework`. Объекты разделены по схемам:
- `forum` — нормализованные данные форума и аналитические представления;
- `audit` — журнал изменений;
- `report` — денормализованная отчётная витрина.

## Учебное объяснение SQL

Подробный разбор каждого скрипта, SQL-команд, psql-команд, функций, триггеров, представлений, ролей и RLS находится в [SQL_EXPLAINED.md](./SQL_EXPLAINED.md). Это отдельная инструкция для изучения и подготовки к защите.

## Порядок запуска

Подключитесь суперпользователем PostgreSQL. Скрипты рассчитаны на первоначальное развёртывание пустой базы, а не на повторный запуск поверх существующих объектов.

1. В БД `postgres` выполните `00_create_database.sql`.
2. Подключитесь к `forum_coursework`.
3. Выполните в указанном порядке. Для автоматического запуска всех шагов можно использовать `00_run_all.psql` (запускать из корня репозитория):

```bash
psql -U postgres -d postgres -f db/coursework/00_run_all.psql
```

При ручном запуске выполните:

| Порядок | Файл | Назначение |
|---:|---|---|
| 1 | `01_roles_and_schema.sql` | Роли и схемы |
| 2 | `02_tables_constraints_indexes.sql` | Таблицы, UUID, связи, ограничения и индексы |
| 3 | `03_functions_views_triggers.sql` | Базовые представления, функции, триггеры и аудит |
| 4 | `04_row_level_security.sql` | Привилегии и политики RLS |
| 5 | `05_report.sql` | Денормализованная таблица и функция пересчёта |
| 6 | `06_seed_data.sql` | Демонстрационные данные |
| 7 | `07_analytics_views.sql` | Десять аналитических представлений |
| 8 | `08_demo_queries.sql` | Запросы для демонстрации на защите |

Пример:

```bash
psql -U postgres -d postgres -f db/coursework/00_create_database.sql
psql -U postgres -d forum_coursework -f db/coursework/01_roles_and_schema.sql
```

Повторите вторую команду для файлов 02-08. Перед запуском замените демонстрационные пароли ролей в `01_roles_and_schema.sql`. Пароли/хеши тестовых пользователей в seed-скрипте предназначены для демонстрации структуры данных, а не для входа в приложение.

## Состав базы данных

- 8 основных таблиц: `users`, `threads`, `tags`, `thread_tags`, `posts`, `comments`, `votes`, `user_logins`.
- UUID для всех первичных и внешних ключей.
- PK, FK, UNIQUE, CHECK, NOT NULL и индексы, включая частичный индекс неуспешных входов.
- 12 представлений: два операционных и десять аналитических.
- Функция `forum.get_posts_by_period(from, to, thread_id)`.
- Триггеры автоматического обновления `updated_at`.
- Пользовательский триггер: автор поста не может комментировать собственный пост.
- Аудит INSERT/UPDATE/DELETE для пользователей, контента, голосов и попыток входа.
- Денормализованная таблица `report.forum_activity_daily` и функция `report.refresh_forum_activity_daily(from,to)`.
- Роли PostgreSQL: `forum_admin`, `forum_writer`, `forum_reader`.
- RLS: содержимое видно всем, но writer может создавать/изменять/удалять только собственные записи.

## Аналитические представления

| Представление | Назначение и используемые возможности SQL |
|---|---|
| `forum.inactive_users` | Пользователи без успешных входов; `NOT EXISTS` |
| `forum.last_user_logins` | Последний успешный вход; `ROW_NUMBER`, `COUNT OVER` |
| `forum.staff_last_logins` | Последний вход администраторов и модераторов, число неудачных попыток; скалярные подзапросы |
| `forum.dormant_users` | Старые аккаунты без контентной активности; `EXISTS`, `NOT EXISTS` |
| `forum.avg_actions_per_user_30d` | Средняя активность по ролям; CTE, `LEFT JOIN`, `FILTER`, `ROLLUP` |
| `forum.top5_active_users_7d` | Пять самых активных участников; `GROUP BY`, `FILTER`, `RANK` |
| `forum.typical_login_time` | Типичный час входа; CTE, `AVG`, `MODE`, `HAVING`, `CASE` |
| `forum.users_active_3_days_in_row` | Серии активности от трёх дней; CTE, `UNION`, `ROW_NUMBER`, `HAVING` |
| `forum.login_frequency_by_weekday` | Распределение входов по дням недели; `FILTER`, оконная сумма |
| `forum.fastest_first_action` | Самый быстрый переход от регистрации к первому действию; подзапрос, `MIN`, `RANK`, `INTERVAL` |

Представления основаны на предметной области лабораторной работы №5, но адаптированы к схеме `forum`, UUID и `TIMESTAMPTZ`.

## Демонстрационные данные

Скрипт `06_seed_data.sql` создаёт набор данных, в котором есть разные сценарии активности:
- 25 пользователей: администратор, модераторы и обычные участники;
- 12 тематических тегов;
- 36 тредов;
- 150 постов;
- 300 комментариев;
- 750 голосов;
- 320 попыток входа, включая неуспешные;
- отдельная 20-дневная серия успешных входов для проверки streak-представления.

Пять последних аккаунтов специально оставлены без входов и публикаций, чтобы аналитические представления возвращали не пустой результат и можно было демонстрировать сегментацию неактивных пользователей. Даты формируются относительно текущего времени, поэтому фильтры за последние 7/30 дней остаются актуальными.

## Сценарии для защиты

Готовый набор запросов также собран в `08_demo_queries.sql`.

### 1. Метакоманды psql

```sql
\\l
\\dn+
\\dt forum.*
\\dv forum.*
\\df forum.*
\\du
\\dp forum.*
```

### 2. Список объектов через системный каталог

```sql
SELECT schemaname,tablename
FROM pg_tables
WHERE schemaname IN ('forum','audit','report')
ORDER BY schemaname,tablename;

SELECT table_schema,table_name
FROM information_schema.views
WHERE table_schema IN ('forum','report')
ORDER BY table_schema,table_name;
```

### 3. Аналитические представления

```sql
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
```

### 4. Функция выборки за период

```sql
SELECT *
FROM forum.get_posts_by_period(
 CURRENT_TIMESTAMP-INTERVAL '30 days',CURRENT_TIMESTAMP,NULL
);
```

### 5. Проверка пользовательской целостности

Запрос должен завершиться ошибкой: автор поста пытается оставить комментарий к собственной публикации.

```sql
INSERT INTO forum.comments(post_id,author_id,content)
VALUES(
 md5('forum-post:1')::UUID,
 md5('forum-user:4')::UUID,
 'Сам себе комментарий'
);
```

### 6. Проверка аудита

```sql
UPDATE forum.posts
SET content=content || ' Дополнение.'
WHERE id=md5('forum-post:1')::UUID;

SELECT action,table_name,record_id,changed_at
FROM audit.change_log
ORDER BY changed_at DESC
LIMIT 20;
```

### 7. Формирование отчётной витрины

```sql
SELECT report.refresh_forum_activity_daily(CURRENT_DATE-30,CURRENT_DATE);
SELECT * FROM report.forum_activity_daily ORDER BY activity_date;
```

### 8. Проверка RLS

Подключитесь как `forum_writer`. Backend должен устанавливать контекст проверенного пользователя внутри транзакции после проверки JWT:

```sql
BEGIN;
SET LOCAL app.user_id='UUID_СУЩЕСТВУЮЩЕГО_ПОЛЬЗОВАТЕЛЯ';
SELECT id,title,author_id FROM forum.threads;
ROLLBACK;
```

Writer может читать общедоступный контент, но изменять и удалять только строки, автором которых является пользователь из `app.user_id`. Без контекста операции записи не пройдут. Нельзя принимать это значение напрямую от клиента: его устанавливает доверенный backend.

Для проверки read-only роли выполните SELECT от `forum_reader`, а затем попробуйте INSERT/UPDATE — операции должны быть запрещены привилегиями.

## Важное замечание об интеграции с Java

Эта папка описывает PostgreSQL-часть курсовой. Для подключения действующего Spring Boot приложения его JPA-сущности, DTO, репозитории, контроллеры и конфигурацию необходимо синхронизировать с UUID и схемой `forum`. Одного изменения SQL недостаточно.