SET ROLE forum_owner;
CREATE TABLE forum.users (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 username VARCHAR(32) NOT NULL UNIQUE,
 email VARCHAR(255) NOT NULL UNIQUE,
 password_hash VARCHAR(255) NOT NULL,
 role VARCHAR(16) NOT NULL DEFAULT 'USER',
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 CONSTRAINT chk_users_role CHECK (role IN ('ADMIN','MODERATOR','USER')),
 CONSTRAINT chk_users_username CHECK (length(btrim(username)) BETWEEN 3 AND 32),
 CONSTRAINT chk_users_email CHECK (position('@' IN email) > 1),
 CONSTRAINT chk_users_password CHECK (length(password_hash) >= 20)
);
CREATE TABLE forum.threads (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 author_id UUID NOT NULL REFERENCES forum.users(id) ON DELETE RESTRICT,
 title VARCHAR(255) NOT NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 CONSTRAINT chk_threads_title CHECK (length(btrim(title)) > 0)
);
CREATE TABLE forum.tags (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 name VARCHAR(32) NOT NULL UNIQUE,
 CONSTRAINT chk_tags_name CHECK (length(btrim(name)) > 0)
);
CREATE TABLE forum.thread_tags (
 thread_id UUID NOT NULL REFERENCES forum.threads(id) ON DELETE CASCADE,
 tag_id UUID NOT NULL REFERENCES forum.tags(id) ON DELETE CASCADE,
 PRIMARY KEY(thread_id, tag_id)
);
CREATE TABLE forum.posts (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 thread_id UUID NOT NULL REFERENCES forum.threads(id) ON DELETE CASCADE,
 author_id UUID NOT NULL REFERENCES forum.users(id) ON DELETE RESTRICT,
 content TEXT NOT NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 CONSTRAINT chk_posts_content CHECK (length(btrim(content)) > 0)
);
CREATE TABLE forum.comments (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 post_id UUID NOT NULL REFERENCES forum.posts(id) ON DELETE CASCADE,
 author_id UUID NOT NULL REFERENCES forum.users(id) ON DELETE RESTRICT,
 content TEXT NOT NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 CONSTRAINT chk_comments_content CHECK (length(btrim(content)) > 0)
);
CREATE TABLE forum.votes (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 user_id UUID NOT NULL REFERENCES forum.users(id) ON DELETE CASCADE,
 post_id UUID NOT NULL REFERENCES forum.posts(id) ON DELETE CASCADE,
 vote_type VARCHAR(4) NOT NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 CONSTRAINT chk_votes_type CHECK (vote_type IN ('UP','DOWN')),
 CONSTRAINT uq_votes_user_post UNIQUE(user_id, post_id)
);
-- Журнал успешных и неуспешных попыток входа для аналитики и аудита безопасности.
CREATE TABLE forum.user_logins (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 user_id UUID NOT NULL REFERENCES forum.users(id) ON DELETE CASCADE,
 login_time TIMESTAMPTZ NOT NULL DEFAULT now(),
 is_successful BOOLEAN NOT NULL DEFAULT TRUE,
 ip_address INET,
 user_agent VARCHAR(512)
);
CREATE TABLE audit.change_log (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 actor_id UUID,
 action VARCHAR(10) NOT NULL CHECK (action IN ('INSERT','UPDATE','DELETE')),
 table_name TEXT NOT NULL,
 record_id UUID,
 old_data JSONB,
 new_data JSONB,
 changed_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX idx_threads_author_created ON forum.threads(author_id, created_at DESC);
CREATE INDEX idx_posts_thread_created ON forum.posts(thread_id, created_at);
CREATE INDEX idx_posts_author ON forum.posts(author_id);
CREATE INDEX idx_comments_post_created ON forum.comments(post_id, created_at);
CREATE INDEX idx_comments_author ON forum.comments(author_id);
CREATE INDEX idx_votes_post ON forum.votes(post_id);
CREATE INDEX idx_thread_tags_tag ON forum.thread_tags(tag_id);
CREATE INDEX idx_user_logins_user_time ON forum.user_logins(user_id, login_time DESC);
CREATE INDEX idx_user_logins_time ON forum.user_logins(login_time DESC);
CREATE INDEX idx_user_logins_failed ON forum.user_logins(login_time DESC) WHERE NOT is_successful;
CREATE INDEX idx_audit_log_changed_at ON audit.change_log(changed_at DESC);
CREATE INDEX idx_audit_log_table_record ON audit.change_log(table_name, record_id);
RESET ROLE;
