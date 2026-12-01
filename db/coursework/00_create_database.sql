-- Выполнять в БД postgres от суперпользователя.
-- CREATE DATABASE нельзя запускать внутри транзакции.
CREATE DATABASE forum_coursework WITH ENCODING 'UTF8' TEMPLATE template0;
