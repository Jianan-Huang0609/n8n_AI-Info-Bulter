-- AI信息聚合系统数据库结构

-- 原始内容表
CREATE TABLE raw_content (
    id SERIAL PRIMARY KEY,
    source VARCHAR(50) NOT NULL,
    title TEXT NOT NULL,
    description TEXT,
    url TEXT UNIQUE,
    published_at TIMESTAMP,
    author VARCHAR(255),
    category VARCHAR(50),
    keywords JSONB,
    importance_score FLOAT DEFAULT 0,
    raw_data JSONB,
    processed BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 每日报告表
CREATE TABLE daily_reports (
    id SERIAL PRIMARY KEY,
    date DATE UNIQUE NOT NULL,
    content_count INTEGER,
    top_keywords JSONB,
    report_data JSONB,
    todo_data JSONB,
    email_sent BOOLEAN DEFAULT FALSE,
    email_sent_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 用户反馈表
CREATE TABLE user_feedback (
    id SERIAL PRIMARY KEY,
    date DATE NOT NULL,
    user_id VARCHAR(100) DEFAULT 'default',
    completed_tasks JSONB,
    ratings JSONB,
    preferences JSONB,
    comments TEXT,
    processed BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 用户偏好表（基于反馈学习）
CREATE TABLE user_preferences (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(100) DEFAULT 'default',
    keyword VARCHAR(255),
    weight FLOAT DEFAULT 1.0,
    source_preference JSONB,
    category_preference JSONB,
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_id, keyword)
);

-- Todo任务表
CREATE TABLE todo_tasks (
    id SERIAL PRIMARY KEY,
    date DATE NOT NULL,
    user_id VARCHAR(100) DEFAULT 'default',
    task_description TEXT NOT NULL,
    priority VARCHAR(20) DEFAULT 'medium',
    estimated_time VARCHAR(50),
    category VARCHAR(50),
    related_content_ids INTEGER[],
    status VARCHAR(20) DEFAULT 'pending',
    completed_at TIMESTAMP,
    feedback_rating INTEGER CHECK (feedback_rating BETWEEN 1 AND 5),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 内容去重表（基于向量相似度）
CREATE TABLE content_vectors (
    id SERIAL PRIMARY KEY,
    content_id INTEGER REFERENCES raw_content(id),
    title_vector FLOAT[],
    description_vector FLOAT[],
    combined_vector FLOAT[],
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 趋势分析表
CREATE TABLE trend_analysis (
    id SERIAL PRIMARY KEY,
    date DATE NOT NULL,
    keyword VARCHAR(255),
    mention_count INTEGER,
    importance_trend FLOAT,
    source_distribution JSONB,
    weekly_change FLOAT,
    monthly_change FLOAT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(date, keyword)
);

-- 创建索引提高查询性能
CREATE INDEX idx_raw_content_published_at ON raw_content(published_at);
CREATE INDEX idx_raw_content_source ON raw_content(source);
CREATE INDEX idx_raw_content_importance ON raw_content(importance_score DESC);
CREATE INDEX idx_daily_reports_date ON daily_reports(date);
CREATE INDEX idx_user_feedback_date ON user_feedback(date);
CREATE INDEX idx_user_preferences_user_keyword ON user_preferences(user_id, keyword);
CREATE INDEX idx_todo_tasks_date_status ON todo_tasks(date, status);
CREATE INDEX idx_trend_analysis_date_keyword ON trend_analysis(date, keyword);

-- GIN索引用于JSONB字段的查询
CREATE INDEX idx_raw_content_keywords ON raw_content USING GIN(keywords);
CREATE INDEX idx_user_feedback_preferences ON user_feedback USING GIN(preferences);

-- 创建更新时间的触发器函数
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

-- 为raw_content表添加更新时间触发器
CREATE TRIGGER update_raw_content_updated_at 
    BEFORE UPDATE ON raw_content 
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- 创建视图：今日热门内容
CREATE VIEW today_hot_content AS
SELECT 
    id,
    source,
    title,
    description,
    url,
    published_at,
    author,
    category,
    keywords,
    importance_score
FROM raw_content 
WHERE DATE(published_at) = CURRENT_DATE 
ORDER BY importance_score DESC 
LIMIT 20;

-- 创建视图：用户个性化推荐权重
CREATE VIEW user_content_weights AS
SELECT 
    rc.id,
    rc.title,
    rc.source,
    rc.importance_score,
    COALESCE(AVG(up.weight), 1.0) as personalized_weight,
    rc.importance_score * COALESCE(AVG(up.weight), 1.0) as final_score
FROM raw_content rc
LEFT JOIN user_preferences up ON up.user_id = 'default' 
    AND (rc.keywords ? up.keyword OR rc.title ILIKE '%' || up.keyword || '%')
WHERE DATE(rc.published_at) = CURRENT_DATE
GROUP BY rc.id, rc.title, rc.source, rc.importance_score
ORDER BY final_score DESC;

-- 创建存储过程：更新用户偏好权重
CREATE OR REPLACE FUNCTION update_user_preferences(
    p_user_id VARCHAR(100),
    p_keywords TEXT[],
    p_weight_adjustment FLOAT
)
RETURNS VOID AS $$
DECLARE
    keyword TEXT;
BEGIN
    FOREACH keyword IN ARRAY p_keywords
    LOOP
        INSERT INTO user_preferences (user_id, keyword, weight)
        VALUES (p_user_id, keyword, 1.0 + p_weight_adjustment)
        ON CONFLICT (user_id, keyword) 
        DO UPDATE SET 
            weight = GREATEST(0.1, user_preferences.weight + p_weight_adjustment),
            last_updated = CURRENT_TIMESTAMP;
    END LOOP;
END;
$$ LANGUAGE plpgsql;

-- 创建存储过程：计算趋势数据
CREATE OR REPLACE FUNCTION calculate_daily_trends()
RETURNS VOID AS $$
DECLARE
    keyword_record RECORD;
BEGIN
    -- 计算每日关键词趋势
    FOR keyword_record IN 
        SELECT 
            keyword,
            COUNT(*) as mention_count,
            AVG(importance_score) as avg_importance
        FROM (
            SELECT 
                jsonb_array_elements_text(keywords) as keyword,
                importance_score
            FROM raw_content 
            WHERE DATE(published_at) = CURRENT_DATE
        ) t
        GROUP BY keyword
        HAVING COUNT(*) >= 3  -- 至少出现3次的关键词
    LOOP
        INSERT INTO trend_analysis (date, keyword, mention_count, importance_trend)
        VALUES (
            CURRENT_DATE,
            keyword_record.keyword,
            keyword_record.mention_count,
            keyword_record.avg_importance
        )
        ON CONFLICT (date, keyword) DO UPDATE SET
            mention_count = keyword_record.mention_count,
            importance_trend = keyword_record.avg_importance;
    END LOOP;
    
    -- 计算周变化和月变化
    UPDATE trend_analysis 
    SET 
        weekly_change = (
            SELECT 
                CASE 
                    WHEN prev.mention_count > 0 
                    THEN (trend_analysis.mention_count - prev.mention_count) * 100.0 / prev.mention_count
                    ELSE 0 
                END
            FROM trend_analysis prev 
            WHERE prev.keyword = trend_analysis.keyword 
                AND prev.date = CURRENT_DATE - INTERVAL '7 days'
        ),
        monthly_change = (
            SELECT 
                CASE 
                    WHEN prev.mention_count > 0 
                    THEN (trend_analysis.mention_count - prev.mention_count) * 100.0 / prev.mention_count
                    ELSE 0 
                END
            FROM trend_analysis prev 
            WHERE prev.keyword = trend_analysis.keyword 
                AND prev.date = CURRENT_DATE - INTERVAL '30 days'
        )
    WHERE date = CURRENT_DATE;
END;
$$ LANGUAGE plpgsql;

-- 示例数据插入（用于测试）
INSERT INTO user_preferences (user_id, keyword, weight) VALUES 
('default', 'GPT', 2.0),
('default', 'OpenAI', 1.8),
('default', 'machine learning', 1.5),
('default', 'startup', 1.3),
('default', 'investment', 1.4);

-- 定期清理旧数据的函数
CREATE OR REPLACE FUNCTION cleanup_old_data()
RETURNS VOID AS $$
BEGIN
    -- 删除90天前的原始内容
    DELETE FROM raw_content WHERE created_at < CURRENT_DATE - INTERVAL '90 days';
    
    -- 删除180天前的用户反馈
    DELETE FROM user_feedback WHERE created_at < CURRENT_DATE - INTERVAL '180 days';
    
    -- 删除已完成超过30天的Todo任务
    DELETE FROM todo_tasks WHERE status = 'completed' AND completed_at < CURRENT_DATE - INTERVAL '30 days';
END;
$$ LANGUAGE plpgsql;