# n8n AI信息聚合工作流创建指南

## 第一步：n8n环境搭建

### 1.1 快速安装n8n

```bash
# 方式1：使用Docker (推荐)
docker run -it --rm \
  --name n8n \
  -p 5678:5678 \
  -v ~/.n8n:/home/node/.n8n \
  n8nio/n8n

# 方式2：使用npm
npm install n8n -g
n8n start

# 访问：http://localhost:5678
```

### 1.2 初始设置
1. 访问 http://localhost:5678
2. 创建管理员账户
3. 设置工作空间名称

## 第二步：配置凭据 (Credentials)

### 2.1 OpenAI凭据
1. 点击右上角用户头像 → Settings → Credentials
2. 点击 "New Credential" → 搜索 "OpenAI"
3. 填入API Key：`sk-your-openai-api-key`
4. 保存为："OpenAI Main"

### 2.2 HTTP认证凭据
1. 新建凭据 → 选择 "HTTP Header Auth"
2. 名称：`YouTube API`
3. Header名：`Authorization`
4. Header值：`Bearer YOUR_YOUTUBE_API_KEY`

1. 新建凭据 → 选择 "HTTP Header Auth"
2. 名称：`Twitter API`
3. Header名：`Authorization`  
4. Header值：`Bearer YOUR_TWITTER_BEARER_TOKEN`

### 2.3 SMTP凭据
1. 新建凭据 → 选择 "SMTP"
2. 配置邮件服务器信息
3. 保存为："Email SMTP"

## 第三步：创建主工作流

### 3.1 创建新工作流
1. 点击 "New Workflow"
2. 重命名为 "AI Daily Intelligence"
3. 保存工作流

### 3.2 添加触发节点
1. 拖拽 "Cron" 节点到画布
2. 配置定时：
   - Expression: `0 6 * * *` (每天早上6点)
   - 或使用图形化界面选择时间

### 3.3 数据抓取节点配置

#### YouTube数据抓取节点
1. 添加 "HTTP Request" 节点
2. 连接到Cron节点
3. 配置参数：
```json
{
  "method": "GET",
  "url": "https://www.googleapis.com/youtube/v3/search",
  "authentication": "predefinedCredentialType",
  "nodeCredentialType": "httpHeaderAuth",
  "qs": {
    "key": "YOUR_YOUTUBE_API_KEY",
    "channelId": "UCbfYPyITQ-7l4upoX8nvctg",
    "part": "snippet",
    "order": "date",
    "maxResults": "20",
    "publishedAfter": "{{ $now.minus({hours: 24}).toISO() }}"
  }
}
```
4. 重命名为："YouTube API"

#### Twitter数据抓取节点
1. 添加 "HTTP Request" 节点
2. 连接到Cron节点  
3. 配置参数：
```json
{
  "method": "GET", 
  "url": "https://api.twitter.com/2/tweets/search/recent",
  "authentication": "predefinedCredentialType",
  "nodeCredentialType": "httpHeaderAuth",
  "qs": {
    "query": "OpenAI OR GPT OR \"large language model\" -is:retweet lang:en",
    "max_results": "50",
    "start_time": "{{ $now.minus({hours: 24}).toISO() }}",
    "tweet.fields": "created_at,author_id,public_metrics",
    "expansions": "author_id",
    "user.fields": "username,name,verified"
  }
}
```
4. 重命名为："Twitter API"

#### ArXiv数据抓取节点
1. 添加 "HTTP Request" 节点
2. 连接到Cron节点
3. 配置参数：
```json
{
  "method": "GET",
  "url": "http://export.arxiv.org/api/query",
  "qs": {
    "search_query": "all:\"artificial intelligence\"",
    "start": "0", 
    "max_results": "20",
    "sortBy": "submittedDate",
    "sortOrder": "descending"
  }
}
```
4. 重命名为："ArXiv API"

### 3.4 数据合并节点
1. 添加 "Merge" 节点
2. 连接所有API节点到Merge节点
3. 配置模式为："Combine" → "Combine All"
4. 重命名为："Merge Data Sources"

## 第四步：数据处理节点

### 4.1 内容预处理节点
1. 添加 "Code" 节点
2. 连接到Merge节点
3. 输入JavaScript代码：

```javascript
// 统一数据格式
const processedItems = [];

for (const item of $input.all()) {
  const data = item.json;
  let processedItem = {};
  
  // YouTube数据处理
  if (data.items && data.items[0] && data.items[0].snippet) {
    data.items.forEach(video => {
      processedItems.push({
        source: 'youtube',
        title: video.snippet.title,
        description: video.snippet.description,
        url: `https://www.youtube.com/watch?v=${video.id.videoId}`,
        publishedAt: video.snippet.publishedAt,
        author: video.snippet.channelTitle,
        category: 'video',
        raw_data: video
      });
    });
  }
  
  // Twitter数据处理  
  else if (data.data && Array.isArray(data.data)) {
    const users = data.includes?.users || [];
    data.data.forEach(tweet => {
      const author = users.find(u => u.id === tweet.author_id);
      processedItems.push({
        source: 'twitter',
        title: tweet.text.substring(0, 100) + '...',
        description: tweet.text,
        url: `https://twitter.com/i/status/${tweet.id}`,
        publishedAt: tweet.created_at,
        author: author?.name || 'Unknown',
        category: 'social',
        metrics: tweet.public_metrics,
        raw_data: tweet
      });
    });
  }
  
  // ArXiv数据处理
  else if (typeof data === 'string' && data.includes('<entry>')) {
    const entries = data.match(/<entry[\s\S]*?<\/entry>/g) || [];
    entries.forEach(entry => {
      const title = entry.match(/<title>([\s\S]*?)<\/title>/)?.[1]?.trim();
      const summary = entry.match(/<summary>([\s\S]*?)<\/summary>/)?.[1]?.trim();
      const published = entry.match(/<published>([\s\S]*?)<\/published>/)?.[1]?.trim();
      const link = entry.match(/<id>([\s\S]*?)<\/id>/)?.[1]?.trim();
      
      if (title && summary) {
        processedItems.push({
          source: 'arxiv',
          title: title,
          description: summary.substring(0, 300) + '...',
          url: link,
          publishedAt: published,
          author: 'ArXiv',
          category: 'research',
          raw_data: { title, summary, published, link }
        });
      }
    });
  }
}

return processedItems.map(item => ({ json: item }));
```

4. 重命名为："Data Processor"

### 4.2 智能评分节点
1. 添加 "Code" 节点
2. 连接到数据处理节点
3. 输入评分算法：

```javascript
// AI关键词权重表
const aiKeywords = {
  'GPT': 3, 'ChatGPT': 3, 'OpenAI': 3, 'Claude': 3,
  'LLM': 2, 'machine learning': 2, 'deep learning': 2,
  'AI': 2, 'artificial intelligence': 2,
  'startup': 1.5, 'funding': 1.5, 'investment': 1.5
};

// 计算重要性分数
function calculateImportance(item) {
  let score = 0;
  const text = (item.title + ' ' + item.description).toLowerCase();
  
  // 关键词匹配
  Object.entries(aiKeywords).forEach(([keyword, weight]) => {
    if (text.includes(keyword.toLowerCase())) {
      score += weight;
    }
  });
  
  // 来源权重
  const sourceWeights = { arxiv: 2, youtube: 1.5, twitter: 1 };
  score *= (sourceWeights[item.source] || 1);
  
  // 时间权重（越新越重要）
  const publishedAt = new Date(item.publishedAt);
  const hoursOld = (Date.now() - publishedAt) / (1000 * 60 * 60);
  const timeWeight = Math.max(0.5, 2 - hoursOld / 12);
  score *= timeWeight;
  
  return Math.round(score * 100) / 100;
}

// 去重函数
function removeDuplicates(items) {
  const seen = new Set();
  return items.filter(item => {
    const key = item.title.toLowerCase().substring(0, 50);
    if (seen.has(key)) return false;
    seen.add(key);
    return true;
  });
}

// 处理所有项目
const items = $input.all().map(item => item.json);
const scoredItems = items.map(item => ({
  ...item,
  importanceScore: calculateImportance(item),
  keywords: Object.keys(aiKeywords).filter(k => 
    (item.title + ' ' + item.description).toLowerCase().includes(k.toLowerCase())
  )
}));

// 去重并排序
const uniqueItems = removeDuplicates(scoredItems);
const sortedItems = uniqueItems.sort((a, b) => b.importanceScore - a.importanceScore);

return sortedItems.slice(0, 50).map(item => ({ json: item }));
```

4. 重命名为："Smart Scorer"

## 第五步：AI内容生成

### 5.1 日报生成节点
1. 添加 "OpenAI" 节点
2. 连接到智能评分节点
3. 配置参数：
   - Credential: "OpenAI Main"  
   - Model: "gpt-4"
   - Operation: "Text"
4. 在Prompt中输入：

```
基于以下AI相关内容，生成一份专业的中文AI日报，包括：

1. 今日AI热点总结（3-5个要点）
2. 重要技术进展
3. 商业应用洞察
4. 值得关注的研究论文  
5. 个人学习建议

内容数据：
{{ JSON.stringify($json.slice(0, 10), null, 2) }}

请用中文撰写，保持专业性和可读性，字数控制在800-1200字。
```

5. 重命名为："Daily Report Generator"

### 5.2 Todo生成节点  
1. 添加 "OpenAI" 节点
2. 连接到智能评分节点
3. 配置与日报节点相同的凭据和模型
4. Prompt内容：

```
基于用户的个人发展目标和今日AI内容，生成3-5个具体的行动任务：

用户发展目标：
- 商业发展：探索AI商业应用，识别投资机会
- AI技术发展：跟上AI技术趋势，提升工具使用能力

今日内容要点：
{{ JSON.stringify($json.slice(0, 15).map(item => ({title: item.title, source: item.source, keywords: item.keywords})), null, 2) }}

请为每个任务提供：
- 任务描述（具体可执行）
- 预估耗时
- 优先级（高/中/低）  
- 相关资源

用中文回复，格式清晰。
```

5. 重命名为："Todo Generator"

## 第六步：邮件发送配置

### 6.1 邮件发送节点
1. 添加 "Send Email" 节点
2. 连接到日报和Todo生成节点
3. 配置参数：
   - Credential: "Email SMTP"
   - To Email: "your-email@example.com"
   - Subject: `AI Daily Brief - {{ $now.format('yyyy-MM-dd') }}`
   - Email Format: "HTML"
4. HTML内容模板：

```html
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <style>
        body { font-family: Arial, sans-serif; max-width: 800px; margin: 0 auto; padding: 20px; }
        .header { background: #1a365d; color: white; padding: 20px; border-radius: 8px; margin-bottom: 20px; }
        .section { margin-bottom: 30px; }
        .content-item { background: #f7fafc; padding: 15px; margin: 10px 0; border-radius: 5px; }
    </style>
</head>
<body>
    <div class="header">
        <h1>🤖 AI Daily Brief</h1>
        <p>{{ $now.format('yyyy年MM月dd日') }}</p>
    </div>
    
    <div class="section">
        <h2>📊 今日AI概览</h2>
        <div class="content-item">
            {{ $node["Daily Report Generator"].json.choices[0].message.content }}
        </div>
    </div>
    
    <div class="section">
        <h2>✅ 今日行动清单</h2>
        <div class="content-item">
            {{ $node["Todo Generator"].json.choices[0].message.content }}
        </div>
    </div>
    
    <div class="section">
        <h2>🔥 热门内容</h2>
        {{ $node["Smart Scorer"].json.slice(0, 5).map(item => 
            '<div class="content-item">' +
            '<h4>' + item.title + '</h4>' +
            '<p><strong>来源:</strong> ' + item.source.toUpperCase() + ' | <strong>重要性:</strong> ' + item.importanceScore + '/10</p>' +
            '<p>' + item.description.substring(0, 200) + '...</p>' +
            '<p><a href="' + item.url + '">查看详情</a></p>' +
            '</div>'
        ).join('') }}
    </div>
</body>
</html>
```

5. 重命名为："Send Daily Email"

## 第七步：反馈处理工作流

### 7.1 创建反馈Webhook
1. 新建工作流："Feedback Handler"
2. 添加 "Webhook" 节点
3. 配置：
   - HTTP Method: "POST"
   - Path: "ai-feedback"
4. 重命名为："Feedback Webhook"

### 7.2 反馈处理节点
1. 添加 "Code" 节点
2. 连接到Webhook节点
3. JavaScript代码：

```javascript
// 处理邮件反馈
const feedbackData = $json.body;
const emailContent = feedbackData.emailContent || '';

const processedFeedback = {
  userId: 'default',
  date: new Date().toISOString().split('T')[0],
  completedTasks: [],
  ratings: {},
  comments: emailContent
};

// 解析结构化反馈
const lines = emailContent.split('\n');
let currentTask = null;

for (const line of lines) {
  const cleanLine = line.trim();
  if (cleanLine.startsWith('完成任务：')) {
    currentTask = cleanLine.replace('完成任务：', '').trim();
    processedFeedback.completedTasks.push({
      taskId: currentTask,
      completedAt: new Date().toISOString()
    });
  } else if (cleanLine.startsWith('评分：') && currentTask) {
    const ratingMatch = cleanLine.match(/(\d+)/);
    if (ratingMatch) {
      const rating = Math.min(5, Math.max(1, parseInt(ratingMatch[1])));
      processedFeedback.ratings[currentTask] = rating;
    }
  }
}

return [{ json: processedFeedback }];
```

4. 重命名为："Process Feedback"

## 第八步：测试和调试

### 8.1 单节点测试
1. 右键任意节点 → "Execute Node"
2. 查看输出数据格式
3. 调整代码和配置

### 8.2 完整工作流测试
1. 点击工作流左上角的执行按钮
2. 观察每个节点的执行状态
3. 检查邮件是否成功发送

### 8.3 调试技巧
- 使用 `console.log()` 在Code节点中调试
- 查看节点执行历史
- 使用 "Sticky Note" 节点添加注释

## 第九步：生产环境部署

### 9.1 激活工作流
1. 点击工作流右上角的 "Inactive" 开关
2. 确保状态变为 "Active"

### 9.2 监控设置
1. Settings → Executions → 保留执行历史
2. 设置错误通知邮箱
3. 定期检查执行状态

## 串联使用流程图

```
定时触发(6:00)
    ↓
并行数据抓取
├── YouTube API
├── Twitter API  
└── ArXiv API
    ↓
数据合并
    ↓
内容预处理
    ↓
智能评分排序
    ↓   ↓
日报生成  Todo生成
    ↓   ↓
    邮件发送
    ↓
完成记录
```

现在你可以按照这个指南逐步在n8n中创建完整的AI信息聚合工作流了！每个步骤都有详细的配置说明，遇到问题时可以参考调试部分。