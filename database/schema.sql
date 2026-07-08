CREATE TABLE hosts (
    host_id UUID PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    email_verified BOOLEAN NOT NULL DEFAULT FALSE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE refresh_tokens (
    refresh_token_id UUID PRIMARY KEY,
    host_id UUID NOT NULL,
    token_hash TEXT NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    revoked_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_refresh_tokens_host
        FOREIGN KEY (host_id)
        REFERENCES hosts(host_id)
        ON DELETE CASCADE
);

CREATE TABLE quizzes (
    quiz_id UUID PRIMARY KEY,
    host_id UUID NOT NULL,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    creation_type VARCHAR(20) NOT NULL,
    explanation_type VARCHAR(20) NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'DRAFT',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_quizzes_host
        FOREIGN KEY (host_id)
        REFERENCES hosts(host_id)
        ON DELETE CASCADE,
    CONSTRAINT chk_quiz_creation_type
        CHECK (creation_type IN ('MANUAL', 'AI_GENERATED')),
    CONSTRAINT chk_quiz_explanation_type
        CHECK (explanation_type IN ('NONE', 'MANUAL', 'AI_GENERATED')),
    CONSTRAINT chk_quiz_status
        CHECK (status IN ('DRAFT', 'PUBLISHED', 'ARCHIVED'))
);

CREATE TABLE questions (
    question_id UUID PRIMARY KEY,
    quiz_id UUID NOT NULL,
    question_text TEXT NOT NULL,
    question_type VARCHAR(30) NOT NULL,
    marks INTEGER NOT NULL,
    explanation TEXT,
    display_order INTEGER NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_questions_quiz
        FOREIGN KEY (quiz_id)
        REFERENCES quizzes(quiz_id)
        ON DELETE CASCADE,
    CONSTRAINT chk_question_type
        CHECK (
            question_type IN (
                'SINGLE_CORRECT_MCQ',
                'MULTIPLE_CORRECT_MCQ',
                'TRUE_FALSE'
            )
        ),
    CONSTRAINT chk_question_marks
        CHECK (marks > 0),
    CONSTRAINT uq_quiz_display_order
        UNIQUE (quiz_id, display_order)
);

CREATE TABLE options (
    option_id UUID PRIMARY KEY,
    question_id UUID NOT NULL,
    option_text TEXT NOT NULL,
    is_correct BOOLEAN NOT NULL DEFAULT FALSE,
    display_order INTEGER NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_options_question
        FOREIGN KEY (question_id)
        REFERENCES questions(question_id)
        ON DELETE CASCADE,
    CONSTRAINT chk_option_display_order
        CHECK (display_order BETWEEN 1 AND 4),
    CONSTRAINT uq_question_display_order
        UNIQUE (question_id, display_order)
);

CREATE TABLE quiz_sessions (
    session_id UUID PRIMARY KEY,
    quiz_id UUID NOT NULL,
    session_name VARCHAR(255) NOT NULL,
    session_type VARCHAR(20) NOT NULL,
    room_code VARCHAR(10) UNIQUE,
    join_policy VARCHAR(30) NOT NULL,
    max_attempts INTEGER NOT NULL DEFAULT 1,
    randomize_questions BOOLEAN NOT NULL DEFAULT FALSE,
    randomize_options BOOLEAN NOT NULL DEFAULT FALSE,
    fullscreen_required BOOLEAN NOT NULL DEFAULT FALSE,
    tab_switch_detection BOOLEAN NOT NULL DEFAULT FALSE,
    copy_paste_prevention BOOLEAN NOT NULL DEFAULT FALSE,
    max_allowed_violations INTEGER NOT NULL DEFAULT 0,
    auto_submit_on_violation BOOLEAN NOT NULL DEFAULT FALSE,
    session_locked BOOLEAN NOT NULL DEFAULT FALSE,
    starts_at TIMESTAMPTZ NOT NULL,
    ends_at TIMESTAMPTZ,
    status VARCHAR(20) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_quiz_sessions_quiz
        FOREIGN KEY (quiz_id)
        REFERENCES quizzes(quiz_id)
        ON DELETE CASCADE,
    CONSTRAINT chk_session_type
        CHECK (session_type IN ('LIVE', 'PRACTICE')),
    CONSTRAINT chk_join_policy
        CHECK (
            join_policy IN (
                'PUBLIC',
                'EMAIL',
                'EMAIL_DOMAIN',
                'ROLL_NUMBER',
                'INVITE_ONLY'
            )
        ),
    CONSTRAINT chk_max_attempts
        CHECK (max_attempts >= 1),
    CONSTRAINT chk_max_allowed_violations
        CHECK (max_allowed_violations >= 0),
    CONSTRAINT chk_session_status
        CHECK (
            status IN (
                'SCHEDULED',
                'ACTIVE',
                'COMPLETED'
            )
        ),
    CONSTRAINT chk_session_time
        CHECK (
            ends_at IS NULL
            OR ends_at > starts_at
        )
);

CREATE TABLE participant_sessions (
    participant_session_id UUID PRIMARY KEY,
    session_id UUID NOT NULL,
    participant_token UUID NOT NULL UNIQUE,
    nickname VARCHAR(100),
    email VARCHAR(255),
    roll_number VARCHAR(50),
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    submitted_at TIMESTAMPTZ,
    score NUMERIC(6,2) NOT NULL DEFAULT 0,
    status VARCHAR(20) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_participant_sessions_session
        FOREIGN KEY (session_id)
        REFERENCES quiz_sessions(session_id)
        ON DELETE CASCADE,
    CONSTRAINT chk_participant_session_status
        CHECK (
            status IN (
                'IN_PROGRESS',
                'SUBMITTED'
            )
        ),
    CONSTRAINT chk_participant_score
        CHECK (score >= 0),
    CONSTRAINT chk_submission_time
        CHECK (
            submitted_at IS NULL
            OR submitted_at >= joined_at
        )
);

CREATE TABLE responses (
    response_id UUID PRIMARY KEY,
    participant_session_id UUID NOT NULL,
    question_id UUID NOT NULL,
    is_correct BOOLEAN NOT NULL,
    marks_awarded NUMERIC(6,2) NOT NULL DEFAULT 0,
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_responses_participant_session
        FOREIGN KEY (participant_session_id)
        REFERENCES participant_sessions(participant_session_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_responses_question
        FOREIGN KEY (question_id)
        REFERENCES questions(question_id)
        ON DELETE CASCADE,
    CONSTRAINT uq_participant_question
        UNIQUE (participant_session_id, question_id),
    CONSTRAINT chk_marks_awarded
        CHECK (marks_awarded >= 0)
);

CREATE TABLE response_selections (
    response_selection_id UUID PRIMARY KEY,
    response_id UUID NOT NULL,
    option_id UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_response_selections_response
        FOREIGN KEY (response_id)
        REFERENCES responses(response_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_response_selections_option
        FOREIGN KEY (option_id)
        REFERENCES options(option_id)
        ON DELETE CASCADE,
    CONSTRAINT uq_response_option
        UNIQUE (response_id, option_id)
);

CREATE TABLE security_violations (
    violation_id UUID PRIMARY KEY,
    participant_session_id UUID NOT NULL,
    violation_type VARCHAR(30) NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_security_violations_participant_session
        FOREIGN KEY (participant_session_id)
        REFERENCES participant_sessions(participant_session_id)
        ON DELETE CASCADE,
    CONSTRAINT chk_violation_type
        CHECK (
            violation_type IN (
                'TAB_SWITCH',
                'FULLSCREEN_EXIT',
                'COPY_PASTE'
            )
        )
);

CREATE TABLE session_allowed_email_addresses (
    allowed_email_id UUID PRIMARY KEY,
    session_id UUID NOT NULL,
    email VARCHAR(255) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_allowed_email_addresses_session
        FOREIGN KEY (session_id)
        REFERENCES quiz_sessions(session_id)
        ON DELETE CASCADE,
    CONSTRAINT uq_session_email
        UNIQUE (session_id, email)
);

CREATE TABLE session_allowed_email_domains (
    allowed_domain_id UUID PRIMARY KEY,
    session_id UUID NOT NULL,
    email_domain VARCHAR(255) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_allowed_email_domains_session
        FOREIGN KEY (session_id)
        REFERENCES quiz_sessions(session_id)
        ON DELETE CASCADE,
    CONSTRAINT uq_session_email_domain
        UNIQUE (session_id, email_domain)
);

CREATE TABLE session_allowed_roll_numbers (
    allowed_roll_number_id UUID PRIMARY KEY,
    session_id UUID NOT NULL,
    roll_number VARCHAR(50) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_allowed_roll_numbers_session
        FOREIGN KEY (session_id)
        REFERENCES quiz_sessions(session_id)
        ON DELETE CASCADE,
    CONSTRAINT uq_session_roll_number
        UNIQUE (session_id, roll_number)
);