# n8n实践操作手册 - 详细步骤

## 开始前的准备工作

### 必需的API密钥获取

#### 1. OpenAI API密钥
```bash
# 访问 https://platform.openai.com/api-keys
# 点击 "Create new secret key"  
# 复制密钥: sk-proj-xxxxxxxxxxxx
```

#### 2. YouTube Data API密钥  
```bash
# 1. 访问 https://console.cloud.google.com/
# 2. 创建项目或选择现有项目
# 3. 启用 YouTube Data API v3
# 4. 凭据 → 创建凭据 → API密钥
# 5. 复制密钥: AIzaSyxxxxxxxxxx
```

#### 3. Twitter API Bearer Token
```bash
# 1. 访问 https://developer.twitter.com/
# 2. 申请开发者账户
# 3. 创建应用
# 4. 获取 Bearer Token: AAAAAAAAAAAAAAAAAxxxxxxxxxx
```

## 详细创建步骤

### 第一步：n8n基础设置

#### 1.1 启动n8n
```bash
# 使用Docker启动 (推荐)
docker run -it --rm \
  --name n8n \
  -p 5678:5678 \
  -e WEBHOOK_URL=http://localhost:5678 \
  -v ~/.n8n:/home/node/.n8n \
  n8nio/n8n

# 或者使用npx
npx n8n
```

#### 1.2 初次访问配置
1. 浏览器打开: `http://localhost:5678`
2. 设置管理员邮箱和密码
3. 选择使用方式 (个人使用)

### 第二步：凭据配置 (重要!)

#### 2.1 OpenAI凭据配置
1. 点击右上角头像 → `Settings`
2. 左侧菜单选择 `Credentials`  
3. 点击 `Add Credential`
4. 搜索并选择 `OpenAI`
5. 填入配置:
   - **Name**: `OpenAI-Main`
   - **API Key**: `sk-proj-your-key-here`
6. 点击 `Save`

#### 2.2 HTTP Header认证 (用于API调用)
**YouTube凭据:**
1. `Add Credential` → 搜索 `HTTP Header Auth`
2. 填入配置:
   - **Name**: `YouTube-API`
   - **Header Name**: `Authorization`  
   - **Header Value**: `Bearer YOUR_YOUTUBE_API_KEY`
3. 点击 `Save`

**Twitter凭据:**
1. `Add Credential` → 搜索 `HTTP Header Auth`
2. 填入配置:
   - **Name**: `Twitter-API`
   - **Header Name**: `Authorization`
   - **Header Value**: `Bearer YOUR_TWITTER_BEARER_TOKEN`  
3. 点击 `Save`

#### 2.3 SMTP凭据 (邮件发送)
1. `Add Credential` → 搜索 `SMTP`
2. 填入Gmail配置:
   - **Name**: `Gmail-SMTP`
   - **Host**: `smtp.gmail.com`
   - **Port**: `587`
   - **Secure**: 启用
   - **Username**: `your-email@gmail.com`
   - **Password**: `your-app-password` (注意是应用密码，不是登录密码)
3. 点击 `Save`

### 第三步：创建主工作流

#### 3.1 新建工作流
1. 首页点击 `New workflow`
2. 左上角重命名: `AI Daily Intelligence`
3. 按 `Ctrl+S` 保存

#### 3.2 添加定时触发器
1. 点击左侧节点面板的 `Trigger` 分类
2. 拖拽 `Schedule Trigger` 到画布中央
3. 点击节点进行配置:
   - **Trigger Interval**: `Cron`
   - **Cron Expression**: `0 6 * * *` (每天早上6点)
   - 或者选择 `Custom` → 设置具体时间
4. 节点重命名为: `Daily Trigger`

### 第四步：数据抓取节点配置

#### 4.1 YouTube数据抓取
1. 拖拽 `HTTP Request` 节点到画布
2. 连接 `Daily Trigger` → `HTTP Request`
3. 配置参数:

**基础设置:**
- **Method**: `GET`
- **URL**: `https://www.googleapis.com/youtube/v3/search`

**Query Parameters (点击Add Parameter添加):**
```
key: {{ $vars.YOUTUBE_API_KEY }}
channelId: UCbfYPyITQ-7l4upoX8nvctg
part: snippet
order: date  
maxResults: 20
publishedAfter: {{ $now.minus({hours: 24}).toISO() }}
```

**Headers:**
```
Authorization: Bearer YOUR_YOUTUBE_API_KEY
```

4. 重命名节点: `YouTube Crawler`

#### 4.2 Twitter数据抓取  
1. 添加新的 `HTTP Request` 节点
2. 连接 `Daily Trigger` → `HTTP Request`
3. 配置参数:

**基础设置:**
- **Method**: `GET`
- **URL**: `https://api.twitter.com/2/tweets/search/recent`
- **Authentication**: `Predefined Credential Type`
- **Credential Type**: `Twitter-API`

**Query Parameters:**
```
query: OpenAI OR GPT OR "large language model" -is:retweet lang:en
max_results: 50
start_time: {{ $now.minus({hours: 24}).toISO() }}
tweet.fields: created_at,author_id,public_metrics
expansions: author_id
user.fields: username,name,verified
```

4. 重命名节点: `Twitter Crawler`

#### 4.3 ArXiv学术论文抓取
1. 添加新的 `HTTP Request` 节点  
2. 连接 `Daily Trigger` → `HTTP Request`
3. 配置参数:

**基础设置:**
- **Method**: `GET`
- **URL**: `http://export.arxiv.org/api/query`

**Query Parameters:**
```
search_query: all:"artificial intelligence" OR all:"machine learning"
start: 0
max_results: 20  
sortBy: submittedDate
sortOrder: descending
```

4. 重命名节点: `ArXiv Crawler`

### 第五步：数据合并和处理

#### 5.1 数据合并节点
1. 拖拽 `Merge` 节点到画布
2. 将三个爬虫节点都连接到 `Merge` 节点:
   - `YouTube Crawler` → `Merge` (Input 1)
   - `Twitter Crawler` → `Merge` (Input 2)  
   - `ArXiv Crawler` → `Merge` (Input 3)
3. 配置 `Merge` 节点:
   - **Mode**: `Combine`
   - **Combination Mode**: `Combine All`
4. 重命名: `Data Merger`

#### 5.2 数据预处理节点
1. 添加 `Code` 节点
2. 连接 `Data Merger` → `Code`  
3. 在代码编辑器中输入以下JavaScript代码:

```javascript
// 统一处理各种来源的数据格式
const processedItems = [];

// 处理输入的所有数据
for (const inputItem of $input.all()) {
  const data = inputItem.json;
  
  // YouTube数据处理
  if (data.items && Array.isArray(data.items)) {
    for (const video of data.items) {
      if (video.snippet && video.id && video.id.videoId) {
        processedItems.push({
          source: 'youtube',
          title: video.snippet.title,
          description: video.snippet.description || '',
          url: `https://www.youtube.com/watch?v=${video.id.videoId}`,
          publishedAt: video.snippet.publishedAt,
          author: video.snippet.channelTitle,
          thumbnail: video.snippet.thumbnails?.medium?.url || '',
          category: 'video',
          rawData: video
        });
      }
    }
  }
  
  // Twitter数据处理
  else if (data.data && Array.isArray(data.data)) {
    const users = data.includes?.users || [];
    for (const tweet of data.data) {
      const author = users.find(u => u.id === tweet.author_id);
      processedItems.push({
        source: 'twitter',
        title: tweet.text.length > 100 ? tweet.text.substring(0, 100) + '...' : tweet.text,
        description: tweet.text,
        url: `https://twitter.com/i/status/${tweet.id}`,
        publishedAt: tweet.created_at,
        author: author?.name || 'Unknown User',
        username: author?.username || '',
        metrics: tweet.public_metrics || {},
        category: 'social',
        rawData: tweet
      });
    }
  }
  
  // ArXiv数据处理 (XML格式)
  else if (typeof data === 'string' && data.includes('<entry>')) {
    const entries = data.match(/<entry[\s\S]*?<\/entry>/g) || [];
    for (const entry of entries) {
      const title = entry.match(/<title>([\s\S]*?)<\/title>/)?.[1]?.replace(/\s+/g, ' ').trim();
      const summary = entry.match(/<summary>([\s\S]*?)<\/summary>/)?.[1]?.replace(/\s+/g, ' ').trim();
      const published = entry.match(/<published>([\s\S]*?)<\/published>/)?.[1]?.trim();
      const link = entry.match(/<id>([\s\S]*?)<\/id>/)?.[1]?.trim();
      
      const authors = [];
      const authorMatches = entry.match(/<name>(.*?)<\/name>/g) || [];
      authorMatches.forEach(match => {
        const name = match.replace(/<\/?name>/g, '').trim();
        if (name) authors.push(name);
      });
      
      if (title && summary && published) {
        // 只处理最近7天的论文
        const pubDate = new Date(published);
        const weekAgo = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000);
        
        if (pubDate > weekAgo) {
          processedItems.push({
            source: 'arxiv',
            title: title,
            description: summary.length > 400 ? summary.substring(0, 400) + '...' : summary,
            url: link,
            publishedAt: published,
            author: authors.slice(0, 3).join(', ') + (authors.length > 3 ? ' 等' : ''),
            category: 'research',
            rawData: { title, summary, published, link, authors }
          });
        }
      }
    }
  }
}

// 返回处理后的数据
return processedItems.map(item => ({ json: item }));
```

4. 重命名节点: `Data Processor`

#### 5.3 智能评分和去重节点
1. 添加新的 `Code` 节点
2. 连接 `Data Processor` → `Code`
3. 输入评分算法代码:

```javascript
// AI相关关键词权重映射
const aiKeywords = {
  // 核心AI技术
  'GPT': 3, 'ChatGPT': 3, 'OpenAI': 3, 'Claude': 3, 'Anthropic': 3,
  'LLM': 2.5, 'large language model': 2.5, 'transformer': 2.5,
  'machine learning': 2, 'deep learning': 2, 'neural network': 2,
  'artificial intelligence': 2, 'AI': 2, 'computer vision': 2,
  'natural language processing': 2, 'NLP': 2, 'MLOps': 2,
  
  // 商业相关
  'startup': 1.8, 'funding': 1.8, 'investment': 1.8, 'IPO': 1.8,
  'venture capital': 1.5, 'VC': 1.5, 'acquisition': 1.5,
  
  // 大公司动态
  'Google': 1.2, 'Microsoft': 1.2, 'Meta': 1.2, 'Amazon': 1.2,
  'Apple': 1.2, 'Tesla': 1.2, 'NVIDIA': 1.5,
  
  // 研究相关
  'research': 1.3, 'paper': 1.3, 'arxiv': 1.5, 'conference': 1.3,
  'dataset': 1.2, 'open source': 1.4, 'GitHub': 1.2
};

// 计算内容重要性分数
function calculateImportanceScore(item) {
  let score = 0;
  const text = `${item.title} ${item.description}`.toLowerCase();
  
  // 1. 关键词权重计算
  const foundKeywords = [];
  Object.entries(aiKeywords).forEach(([keyword, weight]) => {
    if (text.includes(keyword.toLowerCase())) {
      score += weight;
      foundKeywords.push(keyword);
    }
  });
  
  // 2. 来源权重调整
  const sourceWeights = {
    'arxiv': 2.2,    // 学术论文权重最高
    'youtube': 1.6,   // 教育视频较高
    'twitter': 1.0,   // 社交媒体基础权重
    'news': 1.8       // 新闻报道较高
  };
  score *= (sourceWeights[item.source] || 1.0);
  
  // 3. 时间衰减权重
  try {
    const publishedAt = new Date(item.publishedAt);
    const now = new Date();
    const hoursOld = (now - publishedAt) / (1000 * 60 * 60);
    
    // 24小时内权重最高，然后逐渐衰减
    let timeWeight = 1.0;
    if (hoursOld <= 24) {
      timeWeight = 2.0;
    } else if (hoursOld <= 48) {
      timeWeight = 1.5;
    } else if (hoursOld <= 168) { // 一周内
      timeWeight = 1.2;
    } else {
      timeWeight = 0.8;
    }
    score *= timeWeight;
  } catch (error) {
    // 如果时间解析失败，使用默认权重
    score *= 1.0;
  }
  
  // 4. 内容质量权重 (基于描述长度和完整性)
  const descLength = item.description?.length || 0;
  if (descLength > 200) {
    score *= 1.1; // 详细描述加分
  } else if (descLength < 50) {
    score *= 0.9; // 过短描述减分
  }
  
  // 5. 社交媒体特殊处理
  if (item.source === 'twitter' && item.metrics) {
    const engagement = (item.metrics.like_count || 0) + 
                      (item.metrics.retweet_count || 0) * 2 + 
                      (item.metrics.reply_count || 0);
    if (engagement > 100) score *= 1.3;
    else if (engagement > 50) score *= 1.1;
  }
  
  return {
    score: Math.round(score * 100) / 100,
    keywords: foundKeywords
  };
}

// 计算文本相似度 (简化版)
function calculateSimilarity(text1, text2) {
  const words1 = text1.toLowerCase().match(/\w+/g) || [];
  const words2 = text2.toLowerCase().match(/\w+/g) || [];
  
  const set1 = new Set(words1);
  const set2 = new Set(words2);
  
  const intersection = new Set([...set1].filter(x => set2.has(x)));
  const union = new Set([...set1, ...set2]);
  
  return intersection.size / Math.max(union.size, 1);
}

// 去重函数
function removeDuplicates(items, threshold = 0.75) {
  const uniqueItems = [];
  
  for (const item of items) {
    let isDuplicate = false;
    
    for (const uniqueItem of uniqueItems) {
      const similarity = calculateSimilarity(item.title, uniqueItem.title);
      if (similarity > threshold) {
        // 如果是重复内容，保留评分更高的
        if (item.importanceScore > uniqueItem.importanceScore) {
          const index = uniqueItems.indexOf(uniqueItem);
          uniqueItems[index] = item;
        }
        isDuplicate = true;
        break;
      }
    }
    
    if (!isDuplicate) {
      uniqueItems.push(item);
    }
  }
  
  return uniqueItems;
}

// 处理所有输入项目
const items = $input.all().map(input => input.json);

// 计算每个项目的重要性分数和关键词
const scoredItems = items.map(item => {
  const scoreResult = calculateImportanceScore(item);
  return {
    ...item,
    importanceScore: scoreResult.score,
    keywords: scoreResult.keywords,
    processedAt: new Date().toISOString()
  };
});

// 过滤低分内容 (分数小于1.0的内容)
const filteredItems = scoredItems.filter(item => item.importanceScore >= 1.0);

// 去重处理
const uniqueItems = removeDuplicates(filteredItems);

// 按重要性分数排序
const sortedItems = uniqueItems.sort((a, b) => b.importanceScore - a.importanceScore);

// 返回前50个最重要的项目
const finalItems = sortedItems.slice(0, 50);

console.log(`处理完成: 原始${items.length}条 → 过滤${filteredItems.length}条 → 去重${uniqueItems.length}条 → 最终${finalItems.length}条`);

return finalItems.map(item => ({ json: item }));
```

4. 重命名节点: `Smart Scorer & Deduplicator`

### 第六步：AI内容生成

#### 6.1 日报生成节点
1. 添加 `OpenAI` 节点
2. 连接 `Smart Scorer & Deduplicator` → `OpenAI`
3. 配置参数:
   - **Credential**: 选择之前创建的 `OpenAI-Main`
   - **Resource**: `Chat`
   - **Operation**: `Message`
   - **Model**: `gpt-4` (或 `gpt-3.5-turbo` 如果预算有限)
   - **Options** → **Temperature**: `0.3` (保持输出稳定)
   - **Options** → **Max Tokens**: `2000`

4. **Message** 配置 (点击 Add Message):
   - **Role**: `User`
   - **Content**: 输入以下prompt:

```
你是一个专业的AI行业分析师。基于以下收集到的AI相关信息，为我生成一份详细的中文AI日报。

请按以下结构组织内容：

## 🔥 今日AI热点
(总结3-5个最重要的热点，每个用一句话概括)

## 💡 重要技术进展
(重点关注技术突破、新模型发布、开源项目等)

## 💼 商业应用洞察
(关注AI在商业中的应用、投资动态、创业公司动向)

## 📚 值得关注的研究
(重要论文、研究成果、学术动态)

## 🎯 个人行动建议
(基于今日内容，给出3个具体的学习或行动建议)

数据来源 (按重要性排序):
{{ JSON.stringify($json.slice(0, 15).map(item => ({
  title: item.title,
  source: item.source,
  score: item.importanceScore,
  keywords: item.keywords,
  description: item.description.substring(0, 200) + '...'
})), null, 2) }}

要求：
- 用中文撰写，语言专业但易懂
- 总字数800-1200字
- 突出商业价值和技术趋势
- 避免重复内容
- 保持客观分析态度
```

5. 重命名节点: `Daily Report Generator`

#### 6.2 个性化Todo生成节点
1. 添加另一个 `OpenAI` 节点
2. 连接 `Smart Scorer & Deduplicator` → `OpenAI`
3. 使用相同的凭据和基础配置
4. **Message** 内容:

```
作为AI发展顾问，基于今日收集的信息和用户的发展目标，为用户生成今日的具体行动清单。

用户发展目标：
🎯 商业发展：探索AI在各行业的商业应用，识别投资机会和创业方向
🎯 技术发展：跟上最新AI技术趋势，提升AI工具使用能力和理解深度

今日重点内容：
{{ JSON.stringify($json.slice(0, 20).map(item => ({
  title: item.title,
  source: item.source,
  keywords: item.keywords,
  url: item.url,
  score: item.importanceScore
})), null, 2) }}

请生成4-6个具体的行动任务，格式如下：

## 🚀 高优先级任务

### 任务1: [具体任务名称]
- **描述**: [详细说明要做什么]
- **预估时间**: [15-60分钟]
- **预期收益**: [完成这个任务能获得什么]
- **相关资源**: [具体的链接或关键词]

[重复上述格式]

## 📈 中优先级任务

[同样格式的1-2个任务]

## 💡 学习拓展任务

[同样格式的1-2个任务]

要求：
- 任务必须具体可执行
- 时间安排合理 (总计不超过2-3小时)
- 结合用户的商业和技术双重目标
- 包含具体的资源链接
- 用中文撰写，条理清晰
```

5. 重命名节点: `Personalized Todo Generator`

### 第七步：邮件发送配置

#### 7.1 邮件合成节点
1. 添加 `Code` 节点
2. 连接两个OpenAI节点到这个Code节点:
   - `Daily Report Generator` → `Code` (Input 1)
   - `Personalized Todo Generator` → `Code` (Input 2)
3. JavaScript代码:

```javascript
// 获取AI生成的内容
const reportContent = $input.first().json.choices[0].message.content;
const todoContent = $input.last().json.choices[0].message.content;

// 获取原始数据 (从Smart Scorer节点)
const topContent = $node["Smart Scorer & Deduplicator"].json.slice(0, 8);

// 生成HTML邮件内容
const generateEmailHTML = (report, todos, contentItems) => {
  const currentDate = new Date();
  const formattedDate = currentDate.toLocaleDateString('zh-CN', {
    year: 'numeric',
    month: 'long',
    day: 'numeric',
    weekday: 'long'
  });

  // 生成热门内容HTML
  const contentHTML = contentItems.map(item => `
    <div style="background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 8px; padding: 16px; margin-bottom: 12px;">
      <h4 style="margin: 0 0 8px 0; color: #2d3748; font-size: 16px;">
        ${item.title}
      </h4>
      <div style="display: flex; align-items: center; margin-bottom: 8px; font-size: 12px; color: #666;">
        <span style="background: #${item.source === 'arxiv' ? '4299e1' : item.source === 'youtube' ? 'e53e3e' : '1da1f2'}; 
                     color: white; padding: 2px 8px; border-radius: 12px; margin-right: 8px;">
          ${item.source.toUpperCase()}
        </span>
        <span>重要性: ${item.importanceScore}/10</span>
        <span style="margin-left: 12px;">关键词: ${item.keywords.slice(0,3).join(', ')}</span>
      </div>
      <p style="margin: 8px 0; color: #4a5568; line-height: 1.5; font-size: 14px;">
        ${item.description}
      </p>
      <a href="${item.url}" target="_blank" 
         style="color: #4299e1; text-decoration: none; font-size: 14px; font-weight: 500;">
        查看详情 →
      </a>
    </div>
  `).join('');

  return `
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>AI Daily Brief</title>
    <style>
        body {
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", sans-serif;
            line-height: 1.6;
            color: #2d3748;
            max-width: 800px;
            margin: 0 auto;
            padding: 20px;
            background-color: #f7fafc;
        }
        .container {
            background: white;
            border-radius: 12px;
            overflow: hidden;
            box-shadow: 0 10px 25px rgba(0,0,0,0.1);
        }
        .header {
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white;
            padding: 40px 30px;
            text-align: center;
        }
        .header h1 {
            margin: 0;
            font-size: 32px;
            font-weight: 700;
            letter-spacing: -0.5px;
        }
        .header p {
            margin: 12px 0 0 0;
            font-size: 18px;
            opacity: 0.9;
        }
        .section {
            padding: 30px;
            border-bottom: 1px solid #e2e8f0;
        }
        .section:last-child {
            border-bottom: none;
        }
        .section h2 {
            color: #2d3748;
            margin: 0 0 20px 0;
            font-size: 24px;
            font-weight: 600;
            display: flex;
            align-items: center;
        }
        .section h2 .emoji {
            margin-right: 12px;
            font-size: 28px;
        }
        .content-box {
            background: #f8fafc;
            border: 1px solid #e2e8f0;
            border-radius: 8px;
            padding: 24px;
            margin: 16px 0;
            line-height: 1.8;
        }
        .todo-box {
            background: #f0fff4;
            border: 1px solid #c6f6d5;
            border-left: 4px solid #48bb78;
            border-radius: 8px;
            padding: 24px;
            margin: 16px 0;
        }
        .footer {
            background: #edf2f7;
            padding: 30px;
            text-align: center;
            color: #666;
        }
        .footer p {
            margin: 8px 0;
            font-size: 14px;
        }
        .feedback-box {
            background: white;
            border: 1px solid #d1d5db;
            border-radius: 6px;
            padding: 16px;
            margin: 16px auto;
            max-width: 500px;
            text-align: left;
            font-family: 'Courier New', monospace;
            font-size: 13px;
            color: #374151;
        }
        a {
            color: #4299e1;
            text-decoration: none;
        }
        a:hover {
            text-decoration: underline;
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🤖 AI Daily Brief</h1>
            <p>${formattedDate} | 您的专属AI情报中心</p>
        </div>
        
        <div class="section">
            <h2><span class="emoji">📊</span>今日AI概览</h2>
            <div class="content-box">
                ${report.replace(/\n/g, '<br>')}
            </div>
        </div>
        
        <div class="section">
            <h2><span class="emoji">✅</span>今日行动清单</h2>
            <div class="todo-box">
                ${todos.replace(/\n/g, '<br>')}
            </div>
        </div>
        
        <div class="section">
            <h2><span class="emoji">🔥</span>热门内容精选</h2>
            ${contentHTML}
        </div>
        
        <div class="footer">
            <p><strong>📧 任务完成反馈</strong></p>
            <p>完成任务后，请回复此邮件，使用以下格式：</p>
            <div class="feedback-box">
完成任务：任务编号或名称<br>
评分：1-5星<br>
反馈：您的想法和建议<br><br>
示例：<br>
完成任务：阅读GPT-4技术报告<br>
评分：4星<br>
反馈：内容很有价值，建议增加更多实际应用案例
            </div>
            <p style="margin-top: 24px; color: #4299e1; font-weight: 500;">
                💡 系统将根据您的反馈持续优化推荐内容
            </p>
            <p style="color: #999; font-size: 12px; margin-top: 20px;">
                此邮件由AI智能工作流自动生成 | 
                <a href="mailto:your-email@example.com?subject=取消AI日报订阅">取消订阅</a>
            </p>
        </div>
    </div>
</body>
</html>
  `;
};

// 生成最终的邮件数据
const emailHTML = generateEmailHTML(reportContent, todoContent, topContent);

// 统计信息
const stats = {
  totalItems: topContent.length,
  avgScore: Math.round((topContent.reduce((sum, item) => sum + item.importanceScore, 0) / topContent.length) * 100) / 100,
  sources: [...new Set(topContent.map(item => item.source))],
  topKeywords: [...new Set(topContent.flatMap(item => item.keywords || []))].slice(0, 10)
};

return [{
  json: {
    emailHTML: emailHTML,
    subject: `AI Daily Brief - ${new Date().toLocaleDateString('zh-CN')} | ${stats.totalItems}条精选内容`,
    stats: stats,
    reportContent: reportContent,
    todoContent: todoContent
  }
}];
```

4. 重命名节点: `Email Composer`

#### 7.2 发送邮件节点
1. 添加 `Send Email` 节点
2. 连接 `Email Composer` → `Send Email`
3. 配置参数:
   - **Credential**: 选择 `Gmail-SMTP`
   - **From Email**: `your-email@gmail.com`
   - **To Email**: `your-target-email@example.com` (接收日报的邮箱)
   - **Subject**: `{{ $json.subject }}`
   - **Email Format**: `HTML`
   - **Text**: 留空
   - **HTML**: `{{ $json.emailHTML }}`

4. **Options** 配置:
   - **CC**: 可选，抄送其他邮箱
   - **BCC**: 可选，密送邮箱
   - **Reply To**: 设置回复邮箱地址

5. 重命名节点: `Send Daily Email`

### 第八步：数据存储 (可选但推荐)

#### 8.1 添加数据库存储
如果你想保存每日报告数据：

1. 添加 `Postgres` 节点 (需要先配置PostgreSQL凭据)
2. 连接 `Email Composer` → `Postgres`
3. 配置插入操作，保存报告内容和统计数据

### 第九步：测试工作流

#### 9.1 单节点测试
1. 右键任意节点，选择 `Execute Node`
2. 查看输出数据格式是否正确
3. 调试有问题的节点

#### 9.2 完整流程测试
1. 点击工作流左上角的 `Execute Workflow` 按钮
2. 观察每个节点的执行状态 (绿色=成功，红色=失败)
3. 检查最终邮件是否成功发送

#### 9.3 常见问题解决
- **API限制**：检查各API的调用配额
- **认证失败**：重新检查凭据配置
- **数据格式错误**：使用 `console.log()` 调试代码节点

### 第十步：激活和监控

#### 10.1 激活工作流
1. 确认所有测试通过后，点击右上角的 `Inactive` 切换为 `Active`
2. 工作流将按照定时设置自动运行

#### 10.2 监控设置
1. **Settings** → **Executions** → 启用执行历史保存
2. 设置失败通知邮箱
3. 定期检查执行日志

## 反馈处理工作流 (第二个工作流)

### 创建反馈处理工作流
1. 创建新工作流: `Feedback Handler`
2. 添加 `Webhook` 触发器
3. 配置路径: `/ai-feedback`
4. 添加处理反馈的Code节点
5. 连接数据库更新用户偏好

这样，你就拥有了一个完整的AI信息聚合系统！系统会每天早上6点自动运行，为你提供个性化的AI资讯和行动指南。