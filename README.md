# n8n AI信息聚合系统

> 🤖 基于n8n的智能AI信息聚合与个人发展工作流系统

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![n8n](https://img.shields.io/badge/n8n-1.0+-blue.svg)](https://n8n.io/)
[![Python](https://img.shields.io/badge/Python-3.9+-green.svg)](https://python.org/)
[![Docker](https://img.shields.io/badge/Docker-Ready-blue.svg)](https://docker.com/)

## 📋 项目简介

这是一个基于n8n工作流引擎的AI信息聚合系统，能够自动抓取多个平台的AI相关信息，通过智能算法进行内容评分和去重，生成个性化的AI日报和行动清单，帮助用户保持对AI领域发展的敏锐洞察。

### ✨ 核心特性

- 🔄 **自动化工作流**: 基于n8n的可视化工作流编排
- 📊 **多源数据抓取**: 支持YouTube、Twitter、ArXiv、新闻网站等
- 🧠 **智能内容处理**: AI驱动的关键词提取、重要性评分、去重算法
- 📧 **个性化日报**: 自动生成结构化的AI日报和Todo清单
- 📈 **反馈学习**: 基于用户反馈持续优化推荐算法
- 🐳 **容器化部署**: 完整的Docker部署方案
- 📱 **响应式界面**: 现代化的Web管理界面

## 🚀 快速开始

### 环境要求

- Docker & Docker Compose
- Python 3.9+
- PostgreSQL 13+
- n8n 1.0+
- 至少4GB RAM，20GB存储空间

### 一键部署

```bash
# 克隆项目
git clone https://github.com/Jianan-Huang0609/n8n_AI-Info-Bulter.git
cd n8n_AI-Info-Bulter

# 复制并编辑配置文件
cp .env.example .env
nano .env

# 启动所有服务
docker-compose up -d

# 初始化数据库
docker-compose exec db psql -U postgres -d ai_intelligence -f /sql/schema.sql

# 访问服务
echo "n8n工作流: http://localhost:5678"
echo "管理界面: http://localhost:3000"
```

### 30分钟快速部署

1. **获取API密钥** (5分钟)
   - OpenAI API: https://platform.openai.com/api-keys
   - Gmail应用密码: Google账户 → 安全 → 2步验证 → 应用密码

2. **启动n8n** (3分钟)
   ```bash
   docker run -it --rm --name n8n -p 5678:5678 -v ~/.n8n:/home/node/.n8n n8nio/n8n
   ```

3. **配置凭据** (5分钟)
   - 访问 http://localhost:5678
   - 创建管理员账户
   - 配置OpenAI和SMTP凭据

4. **导入工作流** (2分钟)
   - 复制项目中的n8n工作流JSON
   - 导入到n8n界面

5. **测试运行** (10分钟)
   - 修改邮件接收地址
   - 测试完整工作流
   - 检查邮件接收

6. **激活系统** (5分钟)
   - 设置定时触发
   - 激活工作流

## 📁 项目结构

```
n8n_AI-Info-Bulter/
├── 📄 README.md                    # 项目说明文档
├── 📄 ai_workflow_plan.md          # AI工作流设计文档
├── 📄 database_schema.sql          # 数据库结构定义
├── 📄 deployment_guide.md          # 详细部署指南
├── 📄 n8n_practical_guide.md       # n8n实践操作手册
├── 📄 n8n_setup_guide.md          # n8n设置指南
├── 📄 n8n_workflow_framework.json  # n8n工作流配置
├── 📄 python_utilities.py         # Python工具脚本
├── 📄 quick_start_checklist.md    # 快速启动清单
├── 🐳 docker-compose.yml          # Docker编排配置
├── 🐳 Dockerfile                  # Docker镜像构建
├── 📦 package.json                # Node.js依赖管理
├── 🐍 requirements.txt            # Python依赖管理
├── ⚙️ .env.example                # 环境变量示例
├── 📁 scripts/                    # 部署和运行脚本
│   ├── deploy.sh                  # 部署脚本
│   ├── backup.sh                  # 备份脚本
│   └── update.sh                  # 更新脚本
├── 📁 web/                        # Web管理界面
│   ├── src/                       # 前端源码
│   ├── public/                    # 静态资源
│   └── package.json               # 前端依赖
├── 📁 monitoring/                 # 监控配置
│   ├── prometheus.yml             # Prometheus配置
│   └── grafana/                   # Grafana仪表板
└── 📁 nginx/                      # Nginx配置
    └── nginx.conf                 # 反向代理配置
```

## 🔧 核心功能模块

### 1. 信息抓取模块
- **YouTube**: 订阅AI相关频道，获取最新视频信息
- **X (Twitter)**: 监控AI领域关键人物和话题标签
- **ArXiv**: 获取最新AI论文摘要
- **新闻站点**: TechCrunch AI、VentureBeat AI等

### 2. 内容处理模块
- **去重过滤**: 基于标题和内容相似度去重
- **关键词提取**: 识别重要技术术语和概念
- **分类标记**: 按商业应用、技术发展、产品信息分类
- **重要性评分**: 基于个人目标评估内容价值

### 3. 日报生成模块
- **内容摘要**: AI生成简洁摘要
- **趋势分析**: 识别热门话题和新兴趋势
- **个人关联**: 结合商业和AI发展目标
- **格式化输出**: 生成结构化HTML邮件

### 4. Todo生成模块
- **学习任务**: 基于新技术和概念生成学习计划
- **实践项目**: 结合商业目标推荐实践方向
- **跟进任务**: 重要信息的深度研究任务
- **优先级排序**: 基于紧急性和重要性排序

### 5. 反馈循环模块
- **完成状态跟踪**: 记录每日完成的Todo项目
- **知识积累**: 将完成的内容加入个人知识库
- **偏好学习**: 根据完成情况调整推荐算法
- **目标调整**: 基于学习进度动态调整目标

## 🛠️ 技术架构

### 系统架构图
```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   数据源层       │    │   处理层        │    │   应用层        │
├─────────────────┤    ├─────────────────┤    ├─────────────────┤
│ • YouTube API   │───▶│ • n8n工作流     │───▶│ • 日报生成      │
│ • Twitter API   │    │ • 内容处理      │    │ • Todo生成      │
│ • ArXiv API     │    │ • 智能评分      │    │ • 邮件发送      │
│ • 新闻RSS       │    │ • 去重算法      │    │ • 反馈处理      │
└─────────────────┘    └─────────────────┘    └─────────────────┘
                                │
                                ▼
                       ┌─────────────────┐
                       │   数据存储层     │
                       ├─────────────────┤
                       │ • PostgreSQL    │
                       │ • Redis缓存     │
                       │ • 向量数据库    │
                       └─────────────────┘
```

### 技术栈
- **工作流引擎**: n8n 1.0+
- **数据库**: PostgreSQL 13+ + Redis 7+
- **AI服务**: OpenAI GPT-4 + Sentence Transformers
- **容器化**: Docker + Docker Compose
- **前端**: Vue.js + Tailwind CSS
- **监控**: Prometheus + Grafana
- **反向代理**: Nginx

## 📊 使用流程

### 自动化流程
```
1. 早上6点 → 自动抓取各平台数据
2. 数据处理 → AI分析评分排序
3. 内容生成 → 生成日报和Todo
4. 邮件发送 → 发送到指定邮箱
5. 等待反馈 → 用户完成任务后反馈
```

### 用户互动
```
📧 早上收到邮件 → 阅读AI日报 → 执行Todo任务 → 晚上发送反馈
```

**反馈邮件格式示例：**
```
完成任务：阅读GPT-4最新论文
评分：4星
反馈：内容很有价值，希望增加更多实际应用案例

完成任务：研究AI创业公司Anthropic
评分：5星  
反馈：非常有启发，想了解更多投资信息
```

## ⚙️ 配置说明

### 环境变量配置
```bash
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
```

### 个性化配置
```json
{
  "user_goals": {
    "business_goals": [
      "识别AI在金融科技的应用机会",
      "跟踪AI创业公司的融资动态",
      "了解AI工具在提高工作效率方面的应用"
    ],
    "technical_goals": [
      "掌握最新的大语言模型发展",
      "了解AI在代码生成方面的进展",
      "跟踪开源AI项目的发展"
    ]
  }
}
```

## 📈 监控和维护

### 系统监控
- **Prometheus**: 系统指标收集
- **Grafana**: 可视化监控面板
- **日志管理**: 集中化日志收集和分析

### 维护计划
- **每日检查**: 工作流执行状态、邮件发送情况
- **每周维护**: 数据库性能、API配额使用
- **每月优化**: 用户偏好权重、推荐算法调优

## 🚨 故障排除

### 常见问题
1. **OpenAI API调用失败**: 检查API密钥和余额
2. **邮件发送失败**: 确认SMTP配置和应用密码
3. **数据抓取为空**: 检查API权限和时间范围
4. **工作流不执行**: 确认激活状态和定时设置

### 性能优化
- **缓存策略**: Redis缓存API响应
- **并发处理**: 异步数据抓取
- **数据库优化**: 索引优化和分区表

## 📚 文档资源

- [详细部署指南](deployment_guide.md)
- [n8n实践操作手册](n8n_practical_guide.md)
- [快速启动清单](quick_start_checklist.md)
- [AI工作流设计文档](ai_workflow_plan.md)

## 🤝 贡献指南

欢迎提交Issue和Pull Request来改进这个项目！

### 开发环境设置
```bash
# 克隆项目
git clone https://github.com/Jianan-Huang0609/n8n_AI-Info-Bulter.git

# 安装依赖
cd n8n_AI-Info-Bulter
pip install -r requirements.txt
npm install

# 启动开发环境
docker-compose -f docker-compose.dev.yml up -d
```

## 📄 许可证

本项目采用 MIT 许可证 - 查看 [LICENSE](LICENSE) 文件了解详情。

## 👨‍💻 作者

**Jianan Huang**
- 邮箱: JiananH99@Gmail.com
- GitHub: [@Jianan-Huang0609](https://github.com/Jianan-Huang0609)
- 个人标语: 医械RA圈最懂AI · 爱游泳的辩论选手

## 🙏 致谢

感谢以下开源项目和服务：
- [n8n](https://n8n.io/) - 强大的工作流自动化平台
- [OpenAI](https://openai.com/) - 提供先进的AI模型
- [PostgreSQL](https://postgresql.org/) - 可靠的关系型数据库
- [Docker](https://docker.com/) - 容器化部署解决方案

---

**🎉 开始你的AI信息聚合之旅，让AI成为你保持竞争优势的重要工具！**
