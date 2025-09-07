# AI信息聚合系统部署指南

## 快速开始

### 环境要求
- Docker & Docker Compose
- Python 3.9+
- PostgreSQL 13+
- n8n 1.0+
- 至少4GB RAM，20GB存储空间

### 一键部署

```bash
# 克隆项目
git clone <your-repo-url>
cd ai-intelligence-workflow

# 复制并编辑配置文件
cp .env.example .env
nano .env

# 启动所有服务
docker-compose up -d

# 初始化数据库
docker-compose exec db psql -U postgres -d ai_intelligence -f /sql/schema.sql

# 等待服务启动并访问
echo "n8n: http://localhost:5678"
echo "管理界面: http://localhost:3000"
```

## 详细配置

### 1. 环境变量配置 (.env文件)

```env
# 数据库配置
DB_HOST=db
DB_PORT=5432
DB_NAME=ai_intelligence
DB_USER=postgres
DB_PASS=your_secure_password

# API密钥配置
OPENAI_API_KEY=sk-your-openai-key
YOUTUBE_API_KEY=your-youtube-api-key
TWITTER_BEARER_TOKEN=your-twitter-bearer-token

# 邮件配置
SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_USER=your-email@gmail.com
SMTP_PASS=your-app-password

# n8n配置
N8N_BASIC_AUTH_ACTIVE=true
N8N_BASIC_AUTH_USER=admin
N8N_BASIC_AUTH_PASSWORD=your_n8n_password

# 其他配置
TIMEZONE=Asia/Shanghai
RECIPIENT_EMAIL=your-daily-email@example.com
```

### 2. Docker Compose配置

```yaml
# docker-compose.yml
version: '3.8'

services:
  # PostgreSQL数据库
  db:
    image: postgres:13
    environment:
      POSTGRES_DB: ${DB_NAME}
      POSTGRES_USER: ${DB_USER}
      POSTGRES_PASSWORD: ${DB_PASS}
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./sql:/sql
    ports:
      - "5432:5432"
    restart: unless-stopped

  # Redis缓存
  redis:
    image: redis:7-alpine
    volumes:
      - redis_data:/data
    restart: unless-stopped

  # n8n工作流引擎
  n8n:
    image: n8nio/n8n
    environment:
      - DB_TYPE=postgresdb
      - DB_POSTGRESDB_HOST=db
      - DB_POSTGRESDB_PORT=5432
      - DB_POSTGRESDB_DATABASE=${DB_NAME}
      - DB_POSTGRESDB_USER=${DB_USER}
      - DB_POSTGRESDB_PASSWORD=${DB_PASS}
      - N8N_BASIC_AUTH_ACTIVE=${N8N_BASIC_AUTH_ACTIVE}
      - N8N_BASIC_AUTH_USER=${N8N_BASIC_AUTH_USER}
      - N8N_BASIC_AUTH_PASSWORD=${N8N_BASIC_AUTH_PASSWORD}
      - WEBHOOK_URL=http://localhost:5678
      - GENERIC_TIMEZONE=${TIMEZONE}
      - OPENAI_API_KEY=${OPENAI_API_KEY}
      - YOUTUBE_API_KEY=${YOUTUBE_API_KEY}
      - TWITTER_BEARER_TOKEN=${TWITTER_BEARER_TOKEN}
      - SMTP_HOST=${SMTP_HOST}
      - SMTP_PORT=${SMTP_PORT}
      - SMTP_USER=${SMTP_USER}
      - SMTP_PASS=${SMTP_PASS}
    ports:
      - "5678:5678"
    volumes:
      - n8n_data:/home/node/.n8n
      - ./n8n/workflows:/home/node/.n8n/workflows
    depends_on:
      - db
      - redis
    restart: unless-stopped

  # Python工具服务
  ai-processor:
    build: .
    environment:
      - DB_HOST=db
      - DB_PORT=5432
      - DB_NAME=${DB_NAME}
      - DB_USER=${DB_USER}
      - DB_PASS=${DB_PASS}
      - OPENAI_API_KEY=${OPENAI_API_KEY}
      - SMTP_HOST=${SMTP_HOST}
      - SMTP_PORT=${SMTP_PORT}
      - SMTP_USER=${SMTP_USER}
      - SMTP_PASS=${SMTP_PASS}
    volumes:
      - ./logs:/app/logs
    depends_on:
      - db
      - redis
    restart: unless-stopped

  # Web管理界面
  web-ui:
    build: ./web
    environment:
      - REACT_APP_API_BASE_URL=http://localhost:8000
    ports:
      - "3000:3000"
    restart: unless-stopped

  # Nginx反向代理
  nginx:
    image: nginx:alpine
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx/nginx.conf:/etc/nginx/nginx.conf
      - ./ssl:/etc/nginx/ssl
    depends_on:
      - n8n
      - web-ui
    restart: unless-stopped

volumes:
  postgres_data:
  redis_data:
  n8n_data:
```

### 3. Dockerfile配置

```dockerfile
# Dockerfile
FROM python:3.9-slim

WORKDIR /app

# 安装系统依赖
RUN apt-get update && apt-get install -y \
    gcc \
    g++ \
    && rm -rf /var/lib/apt/lists/*

# 安装Python依赖
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# 复制应用代码
COPY . .

# 创建日志目录
RUN mkdir -p logs

# 运行应用
CMD ["python", "workflow.py", "--action", "daily", "--email", "$RECIPIENT_EMAIL"]
```

### 4. Python依赖 (requirements.txt)

```txt
# requirements.txt
psycopg2-binary==2.9.5
requests==2.28.2
numpy==1.24.2
sentence-transformers==2.2.2
openai==0.27.0
python-dotenv==1.0.0
schedule==1.1.0
redis==4.5.1
beautifulsoup4==4.11.2
feedparser==6.0.10
python-dateutil==2.8.2
Pillow==9.4.0
fastapi==0.95.0
uvicorn==0.21.0
pydantic==1.10.7
jinja2==3.1.2
python-multipart==0.0.6
```

## 配置步骤详解

### 步骤1: 获取API密钥

#### OpenAI API密钥
1. 访问 https://platform.openai.com/api-keys
2. 创建新的API密钥
3. 复制并保存到 `.env` 文件

#### YouTube Data API密钥
1. 访问 Google Cloud Console
2. 创建新项目或选择现有项目
3. 启用 YouTube Data API v3
4. 创建凭据 → API密钥
5. 添加到 `.env` 文件

#### Twitter API Bearer Token
1. 访问 https://developer.twitter.com/
2. 申请开发者账户
3. 创建新应用
4. 获取 Bearer Token
5. 添加到 `.env` 文件

### 步骤2: 邮件服务配置

#### Gmail SMTP配置
1. 启用2步验证
2. 生成应用专用密码
3. 使用应用密码而非登录密码

```env
SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_USER=your-email@gmail.com
SMTP_PASS=your-16-digit-app-password
```

#### 其他邮件服务商
```env
# 腾讯企业邮箱
SMTP_HOST=smtp.exmail.qq.com
SMTP_PORT=587

# 阿里云邮件
SMTP_HOST=smtpdm.aliyun.com
SMTP_PORT=25

# Outlook
SMTP_HOST=smtp-mail.outlook.com
SMTP_PORT=587
```

### 步骤3: n8n工作流导入

1. 启动n8n服务
2. 访问 http://localhost:5678
3. 使用设置的用户名密码登录
4. 点击 "导入" → "从剪贴板导入"
5. 粘贴之前提供的JSON工作流配置
6. 配置各节点的凭据信息

### 步骤4: 数据库初始化

```bash
# 进入数据库容器
docker-compose exec db psql -U postgres -d ai_intelligence

# 执行初始化脚本
\i /sql/schema.sql

# 验证表结构
\dt

# 插入测试数据
INSERT INTO user_preferences (user_id, keyword, weight) VALUES 
('default', 'GPT', 2.0),
('default', 'OpenAI', 1.8),
('default', '机器学习', 1.5);
```

### 步骤5: 定时任务配置

```bash
# 编辑crontab
crontab -e

# 添加定时任务
# 每天早上6点运行数据抓取
0 6 * * * cd /path/to/project && python workflow.py --action daily --email your-email@example.com

# 每天晚上11点清理旧数据
0 23 * * * cd /path/to/project && python -c "from workflow import AIIntelligenceWorkflow; w = AIIntelligenceWorkflow(); w.db.execute_query('SELECT cleanup_old_data()')"
```

## 高级配置

### 1. 负载均衡配置 (nginx.conf)

```nginx
upstream n8n_backend {
    server n8n:5678;
}

upstream web_backend {
    server web-ui:3000;
}

server {
    listen 80;
    server_name your-domain.com;
    return 301 https://$server_name$request_uri;
}

server {
    listen 443 ssl http2;
    server_name your-domain.com;
    
    ssl_certificate /etc/nginx/ssl/cert.pem;
    ssl_certificate_key /etc/nginx/ssl/key.pem;
    
    # n8n工作流
    location /n8n/ {
        proxy_pass http://n8n_backend/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        
        # WebSocket支持
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
    }
    
    # Web管理界面
    location / {
        proxy_pass http://web_backend/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
    
    # API端点
    location /api/ {
        proxy_pass http://ai-processor:8000/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
}
```

### 2. 监控配置 (docker-compose.monitoring.yml)

```yaml
version: '3.8'

services:
  # Prometheus监控
  prometheus:
    image: prom/prometheus
    ports:
      - "9090:9090"
    volumes:
      - ./monitoring/prometheus.yml:/etc/prometheus/prometheus.yml
      - prometheus_data:/prometheus
    command:
      - '--config.file=/etc/prometheus/prometheus.yml'
      - '--storage.tsdb.path=/prometheus'
      - '--web.console.libraries=/etc/prometheus/console_libraries'
      - '--web.console.templates=/etc/prometheus/consoles'
    restart: unless-stopped

  # Grafana可视化
  grafana:
    image: grafana/grafana
    ports:
      - "3001:3000"
    environment:
      - GF_SECURITY_ADMIN_PASSWORD=admin123
    volumes:
      - grafana_data:/var/lib/grafana
      - ./monitoring/grafana/dashboards:/var/lib/grafana/dashboards
      - ./monitoring/grafana/provisioning:/etc/grafana/provisioning
    restart: unless-stopped

  # Node Exporter系统监控
  node-exporter:
    image: prom/node-exporter
    ports:
      - "9100:9100"
    restart: unless-stopped

volumes:
  prometheus_data:
  grafana_data:
```

### 3. 备份策略

```bash
#!/bin/bash
# backup.sh - 数据备份脚本

BACKUP_DIR="/backup"
DATE=$(date +%Y%m%d_%H%M%S)

# 数据库备份
docker-compose exec -T db pg_dump -U postgres ai_intelligence > "$BACKUP_DIR/db_backup_$DATE.sql"

# n8n工作流备份
docker-compose exec -T n8n tar -czf - /home/node/.n8n/workflows > "$BACKUP_DIR/n8n_workflows_$DATE.tar.gz"

# 清理7天前的备份
find $BACKUP_DIR -name "*.sql" -mtime +7 -delete
find $BACKUP_DIR -name "*.tar.gz" -mtime +7 -delete

echo "备份完成: $DATE"
```

### 4. 个性化配置

#### 用户目标配置文件 (user_goals.json)
```json
{
  "default": {
    "business_goals": [
      "识别AI在金融科技的应用机会",
      "跟踪AI创业公司的融资动态",
      "了解AI工具在提高工作效率方面的应用"
    ],
    "technical_goals": [
      "掌握最新的大语言模型发展",
      "了解AI在代码生成方面的进展",
      "跟踪开源AI项目的发展"
    ],
    "interests": [
      "GPT", "Claude", "开源AI", "AI创业", "机器学习",
      "自然语言处理", "计算机视觉", "AI伦理"
    ],
    "priority_sources": {
      "arxiv": 2.0,
      "youtube": 1.5,
      "twitter": 1.0
    },
    "language_preference": "zh-cn",
    "email_frequency": "daily",
    "max_content_per_email": 20
  }
}
```

#### 内容过滤配置 (content_filters.json)
```json
{
  "blacklist_keywords": [
    "广告", "推广", "spam"
  ],
  "whitelist_domains": [
    "arxiv.org",
    "youtube.com",
    "twitter.com",
    "techcrunch.com",
    "venturebeat.com"
  ],
  "minimum_importance_score": 2.0,
  "max_content_age_hours": 48,
  "similarity_threshold": 0.85
}
```

## 故障排除

### 常见问题

#### 1. n8n工作流执行失败
```bash
# 查看n8n日志
docker-compose logs n8n

# 检查API密钥配置
docker-compose exec n8n env | grep API

# 重启n8n服务
docker-compose restart n8n
```

#### 2. 数据库连接问题
```bash
# 检查数据库状态
docker-compose exec db pg_isready

# 查看数据库日志
docker-compose logs db

# 重建数据库
docker-compose down
docker volume rm ai-intelligence-workflow_postgres_data
docker-compose up -d
```

#### 3. 邮件发送失败
```bash
# 测试SMTP连接
python3 -c "
import smtplib
smtp = smtplib.SMTP('smtp.gmail.com', 587)
smtp.starttls()
smtp.login('your-email@gmail.com', 'your-app-password')
print('SMTP连接成功')
smtp.quit()
"
```

#### 4. API限制问题
- OpenAI API: 检查配额和限制
- YouTube API: 每日10,000单位限制
- Twitter API: 根据账户类型有不同限制

### 性能优化

#### 1. 数据库优化
```sql
-- 添加索引
CREATE INDEX CONCURRENTLY idx_raw_content_published_importance 
ON raw_content(published_at DESC, importance_score DESC);

-- 分区表（按月分区）
CREATE TABLE raw_content_y2024m01 PARTITION OF raw_content
FOR VALUES FROM ('2024-01-01') TO ('2024-02-01');

-- 定期VACUUM和ANALYZE
SELECT cron.schedule('vacuum-analyze', '0 2 * * *', 'VACUUM ANALYZE;');
```

#### 2. Redis缓存策略
```python
import redis
import json

r = redis.Redis(host='redis', port=6379, db=0)

# 缓存API响应
def cache_api_response(key, data, expires=3600):
    r.setex(key, expires, json.dumps(data))

def get_cached_response(key):
    cached = r.get(key)
    return json.loads(cached) if cached else None
```

#### 3. 并发处理
```python
import asyncio
import aiohttp

async def fetch_multiple_sources(urls):
    async with aiohttp.ClientSession() as session:
        tasks = [fetch_url(session, url) for url in urls]
        results = await asyncio.gather(*tasks, return_exceptions=True)
        return results
```

## 维护指南

### 日常维护任务

#### 每日检查
- [ ] 检查工作流执行状态
- [ ] 确认邮件发送成功
- [ ] 查看错误日志
- [ ] 验证数据抓取量

#### 每周维护
- [ ] 数据库性能检查
- [ ] 清理临时文件
- [ ] 更新用户偏好权重
- [ ] 趋势分析报告

#### 每月维护
- [ ] 系统资源使用评估
- [ ] API配额使用检查
- [ ] 备份数据验证
- [ ] 用户满意度调查

### 升级指南

#### 版本更新流程
1. 备份当前系统
2. 测试新版本兼容性
3. 更新配置文件
4. 逐步滚动更新
5. 验证功能正常

```bash
#!/bin/bash
# upgrade.sh
echo "开始系统升级..."

# 备份
./backup.sh

# 拉取最新镜像
docker-compose pull

# 滚动更新
docker-compose up -d --no-deps ai-processor
docker-compose up -d --no-deps n8n
docker-compose up -d --no-deps web-ui

echo "升级完成，请验证系统功能"
```

通过以上详细的配置和部署指南，你现在应该能够成功搭建和运行这个AI信息聚合系统了。记住要根据你的具体需求调整配置参数，并定期维护系统以确保最佳性能。