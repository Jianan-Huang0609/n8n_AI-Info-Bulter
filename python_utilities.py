#!/usr/bin/env python3
"""
AI信息聚合系统工具脚本集合
包含数据处理、向量计算、趋势分析等功能
"""

import os
import json
import requests
import psycopg2
import numpy as np
from datetime import datetime, timedelta
from typing import List, Dict, Any, Optional
from dataclasses import dataclass
import logging
from sentence_transformers import SentenceTransformer
import openai
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
import smtplib

# 配置日志
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# 配置信息
@dataclass
class Config:
    # 数据库配置
    DB_HOST = os.getenv('DB_HOST', 'localhost')
    DB_PORT = os.getenv('DB_PORT', '5432')
    DB_NAME = os.getenv('DB_NAME', 'ai_intelligence')
    DB_USER = os.getenv('DB_USER', 'postgres')
    DB_PASS = os.getenv('DB_PASS', 'password')
    
    # API配置
    OPENAI_API_KEY = os.getenv('OPENAI_API_KEY')
    YOUTUBE_API_KEY = os.getenv('YOUTUBE_API_KEY')
    TWITTER_BEARER_TOKEN = os.getenv('TWITTER_BEARER_TOKEN')
    
    # 邮件配置
    SMTP_HOST = os.getenv('SMTP_HOST', 'smtp.gmail.com')
    SMTP_PORT = int(os.getenv('SMTP_PORT', '587'))
    SMTP_USER = os.getenv('SMTP_USER')
    SMTP_PASS = os.getenv('SMTP_PASS')
    
    # 其他配置
    VECTOR_MODEL = 'sentence-transformers/all-MiniLM-L6-v2'

class DatabaseManager:
    """数据库管理类"""
    
    def __init__(self, config: Config):
        self.config = config
        self.conn = None
        self.connect()
    
    def connect(self):
        """连接数据库"""
        try:
            self.conn = psycopg2.connect(
                host=self.config.DB_HOST,
                port=self.config.DB_PORT,
                database=self.config.DB_NAME,
                user=self.config.DB_USER,
                password=self.config.DB_PASS
            )
            self.conn.autocommit = True
            logger.info("数据库连接成功")
        except Exception as e:
            logger.error(f"数据库连接失败: {e}")
            raise
    
    def execute_query(self, query: str, params: tuple = None) -> List[Dict]:
        """执行查询"""
        try:
            with self.conn.cursor() as cursor:
                cursor.execute(query, params)
                if cursor.description:
                    columns = [desc[0] for desc in cursor.description]
                    results = cursor.fetchall()
                    return [dict(zip(columns, row)) for row in results]
                return []
        except Exception as e:
            logger.error(f"查询执行失败: {e}")
            raise
    
    def insert_content(self, content_data: Dict) -> int:
        """插入内容数据"""
        query = """
        INSERT INTO raw_content 
        (source, title, description, url, published_at, author, category, keywords, importance_score, raw_data)
        VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
        RETURNING id
        """
        params = (
            content_data.get('source'),
            content_data.get('title'),
            content_data.get('description'),
            content_data.get('url'),
            content_data.get('published_at'),
            content_data.get('author'),
            content_data.get('category'),
            json.dumps(content_data.get('keywords', [])),
            content_data.get('importance_score', 0),
            json.dumps(content_data.get('raw_data', {}))
        )
        
        result = self.execute_query(query, params)
        return result[0]['id'] if result else None

class ContentProcessor:
    """内容处理类"""
    
    def __init__(self, config: Config):
        self.config = config
        self.model = SentenceTransformer(config.VECTOR_MODEL)
        self.db = DatabaseManager(config)
        
        # AI关键词及权重
        self.ai_keywords = {
            'GPT': 3, 'ChatGPT': 3, 'OpenAI': 3, 'Claude': 3, 'Anthropic': 3,
            'LLM': 2, 'large language model': 2, 'transformer': 2,
            'machine learning': 2, 'deep learning': 2, 'neural network': 2,
            'artificial intelligence': 2, 'AI': 2, 'computer vision': 2,
            'natural language processing': 2, 'NLP': 2, 'MLOps': 2,
            'startup': 1.5, 'funding': 1.5, 'investment': 1.5, 'VC': 1.5,
            'Google': 1, 'Microsoft': 1, 'Meta': 1, 'Amazon': 1,
            'research': 1, 'paper': 1, 'conference': 1, 'dataset': 1
        }
    
    def calculate_similarity(self, text1: str, text2: str) -> float:
        """计算文本相似度"""
        try:
            embeddings = self.model.encode([text1, text2])
            similarity = np.dot(embeddings[0], embeddings[1]) / (
                np.linalg.norm(embeddings[0]) * np.linalg.norm(embeddings[1])
            )
            return float(similarity)
        except Exception as e:
            logger.error(f"相似度计算失败: {e}")
            return 0.0
    
    def extract_keywords(self, text: str) -> List[str]:
        """提取关键词"""
        text_lower = text.lower()
        found_keywords = []
        
        for keyword in self.ai_keywords.keys():
            if keyword.lower() in text_lower:
                found_keywords.append(keyword)
        
        return found_keywords
    
    def calculate_importance_score(self, content: Dict) -> float:
        """计算内容重要性分数"""
        score = 0.0
        text = f"{content.get('title', '')} {content.get('description', '')}".lower()
        
        # 关键词权重
        for keyword, weight in self.ai_keywords.items():
            if keyword.lower() in text:
                score += weight
        
        # 来源权重
        source_weights = {
            'arxiv': 2.0,
            'youtube': 1.5,
            'twitter': 1.0,
            'news': 1.5
        }
        source = content.get('source', '').lower()
        score *= source_weights.get(source, 1.0)
        
        # 时间权重（越新越重要）
        published_at = content.get('published_at')
        if published_at:
            try:
                if isinstance(published_at, str):
                    pub_time = datetime.fromisoformat(published_at.replace('Z', '+00:00'))
                else:
                    pub_time = published_at
                
                hours_old = (datetime.now() - pub_time.replace(tzinfo=None)).total_seconds() / 3600
                time_weight = max(0.5, 2 - hours_old / 12)
                score *= time_weight
            except Exception as e:
                logger.warning(f"时间权重计算失败: {e}")
        
        return round(score, 2)
    
    def deduplicate_content(self, content_list: List[Dict], threshold: float = 0.8) -> List[Dict]:
        """内容去重"""
        unique_content = []
        processed_titles = []
        
        for content in sorted(content_list, key=lambda x: x.get('importance_score', 0), reverse=True):
            title = content.get('title', '')
            is_duplicate = False
            
            for processed_title in processed_titles:
                if self.calculate_similarity(title, processed_title) > threshold:
                    is_duplicate = True
                    break
            
            if not is_duplicate:
                unique_content.append(content)
                processed_titles.append(title)
        
        return unique_content
    
    def process_batch_content(self, content_list: List[Dict]) -> List[Dict]:
        """批量处理内容"""
        processed_content = []
        
        for content in content_list:
            # 提取关键词
            text = f"{content.get('title', '')} {content.get('description', '')}"
            content['keywords'] = self.extract_keywords(text)
            
            # 计算重要性分数
            content['importance_score'] = self.calculate_importance_score(content)
            
            # 分类
            if content.get('source') == 'arxiv':
                content['category'] = 'research'
            elif content.get('source') == 'youtube':
                content['category'] = 'educational'
            elif content.get('source') == 'twitter':
                content['category'] = 'news'
            else:
                content['category'] = 'general'
            
            processed_content.append(content)
        
        # 去重
        unique_content = self.deduplicate_content(processed_content)
        
        # 按重要性排序
        unique_content.sort(key=lambda x: x.get('importance_score', 0), reverse=True)
        
        return unique_content

class ReportGenerator:
    """报告生成类"""
    
    def __init__(self, config: Config):
        self.config = config
        self.db = DatabaseManager(config)
        openai.api_key = config.OPENAI_API_KEY
    
    def generate_daily_report(self, content_list: List[Dict]) -> str:
        """生成日报"""
        # 准备数据摘要
        top_content = content_list[:10]
        content_summary = []
        
        for item in top_content:
            content_summary.append({
                'title': item.get('title', ''),
                'source': item.get('source', ''),
                'keywords': item.get('keywords', []),
                'importance': item.get('importance_score', 0)
            })
        
        prompt = f"""
基于以下AI相关内容，生成一份专业的中文AI日报。请包括：

1. 今日AI热点总结（3-5个要点）
2. 重要技术进展
3. 商业应用洞察  
4. 值得关注的研究论文
5. 个人学习建议

内容数据：
{json.dumps(content_summary, ensure_ascii=False, indent=2)}

请用中文撰写，保持专业性和可读性，字数控制在800-1200字。
"""
        
        try:
            response = openai.ChatCompletion.create(
                model="gpt-4",
                messages=[{"role": "user", "content": prompt}],
                max_tokens=2000,
                temperature=0.3
            )
            
            return response.choices[0].message.content
        
        except Exception as e:
            logger.error(f"日报生成失败: {e}")
            return self._generate_fallback_report(content_list)
    
    def generate_todo_list(self, content_list: List[Dict], user_goals: Dict) -> str:
        """生成Todo清单"""
        top_content = content_list[:15]
        
        prompt = f"""
基于用户的个人发展目标和今日AI内容，生成3-5个具体的行动任务：

用户发展目标：
- 商业发展：{user_goals.get('business', '探索AI商业应用，识别投资机会')}
- AI技术发展：{user_goals.get('technical', '跟上AI技术趋势，提升工具使用能力')}

今日内容要点：
{json.dumps([{'title': item.get('title'), 'source': item.get('source'), 'keywords': item.get('keywords')} for item in top_content], ensure_ascii=False)}

请为每个任务提供：
- 任务描述（具体可执行）
- 预估耗时
- 优先级（高/中/低）
- 相关资源或链接

用中文回复，格式清晰。
"""
        
        try:
            response = openai.ChatCompletion.create(
                model="gpt-4",
                messages=[{"role": "user", "content": prompt}],
                max_tokens=1500,
                temperature=0.7
            )
            
            return response.choices[0].message.content
        
        except Exception as e:
            logger.error(f"Todo生成失败: {e}")
            return self._generate_fallback_todos(content_list)
    
    def _generate_fallback_report(self, content_list: List[Dict]) -> str:
        """生成备用报告"""
        top_items = content_list[:5]
        report = f"""# AI Daily Brief - {datetime.now().strftime('%Y-%m-%d')}

## 今日AI热点

"""
        for i, item in enumerate(top_items, 1):
            report += f"{i}. **{item.get('title', '')}**\n"
            report += f"   - 来源: {item.get('source', '').upper()}\n"
            report += f"   - 重要性: {item.get('importance_score', 0)}/10\n"
            if item.get('keywords'):
                report += f"   - 关键词: {', '.join(item.get('keywords', []))}\n"
            report += "\n"
        
        report += """
## 今日建议

1. 关注上述热点内容的深度发展
2. 跟踪相关技术在商业中的应用
3. 思考如何将新技术融入现有工作流程

---
*此报告由AI系统自动生成*
"""
        return report
    
    def _generate_fallback_todos(self, content_list: List[Dict]) -> str:
        """生成备用Todo清单"""
        todos = """# 今日行动清单

## 高优先级任务
1. **阅读今日Top3 AI热点文章**
   - 预估耗时: 30分钟
   - 目标: 了解最新技术发展

2. **研究一个新发现的AI工具**
   - 预估耗时: 45分钟  
   - 目标: 评估商业应用潜力

## 中优先级任务
3. **总结本周AI趋势**
   - 预估耗时: 20分钟
   - 目标: 识别投资机会

## 低优先级任务
4. **更新个人AI知识库**
   - 预估耗时: 15分钟
   - 目标: 建立系统性知识体系
"""
        return todos

class EmailSender:
    """邮件发送类"""
    
    def __init__(self, config: Config):
        self.config = config
    
    def send_daily_report(self, report_content: str, todo_content: str, 
                         recipient_email: str, top_content: List[Dict]) -> bool:
        """发送日报邮件"""
        try:
            # 创建邮件
            msg = MIMEMultipart('alternative')
            msg['Subject'] = f"AI Daily Brief - {datetime.now().strftime('%Y-%m-%d')}"
            msg['From'] = self.config.SMTP_USER
            msg['To'] = recipient_email
            
            # 生成HTML内容
            html_content = self._generate_html_email(report_content, todo_content, top_content)
            
            # 添加HTML部分
            html_part = MIMEText(html_content, 'html', 'utf-8')
            msg.attach(html_part)
            
            # 发送邮件
            with smtplib.SMTP(self.config.SMTP_HOST, self.config.SMTP_PORT) as server:
                server.starttls()
                server.login(self.config.SMTP_USER, self.config.SMTP_PASS)
                server.send_message(msg)
            
            logger.info("邮件发送成功")
            return True
            
        except Exception as e:
            logger.error(f"邮件发送失败: {e}")
            return False
    
    def _generate_html_email(self, report_content: str, todo_content: str, 
                           top_content: List[Dict]) -> str:
        """生成HTML邮件内容"""
        
        # 生成热门内容HTML
        content_html = ""
        for item in top_content[:5]:
            content_html += f"""
            <div style="background: #f7fafc; padding: 15px; margin: 10px 0; border-radius: 5px; border-left: 4px solid #4299e1;">
                <h4 style="margin: 0 0 8px 0; color: #2d3748;">{item.get('title', '')}</h4>
                <p style="margin: 5px 0; color: #666; font-size: 14px;">
                    <strong>来源:</strong> {item.get('source', '').upper()} | 
                    <strong>重要性:</strong> {item.get('importance_score', 0)}/10
                </p>
                <p style="margin: 8px 0; color: #4a5568; line-height: 1.5;">
                    {item.get('description', '')[:200]}...
                </p>
                <p style="margin: 8px 0 0 0;">
                    <a href="{item.get('url', '#')}" target="_blank" style="color: #4299e1; text-decoration: none;">查看详情 →</a>
                </p>
            </div>
            """
        
        html_template = f"""
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>AI Daily Brief</title>
    <style>
        body {{ font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; line-height: 1.6; color: #333; max-width: 800px; margin: 0 auto; padding: 20px; background: #f8fafc; }}
        .container {{ background: white; border-radius: 12px; overflow: hidden; box-shadow: 0 4px 6px rgba(0,0,0,0.1); }}
        .header {{ background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: white; padding: 30px 20px; text-align: center; }}
        .header h1 {{ margin: 0; font-size: 28px; font-weight: 700; }}
        .header p {{ margin: 10px 0 0 0; opacity: 0.9; font-size: 16px; }}
        .section {{ padding: 25px; }}
        .section h2 {{ color: #2d3748; margin: 0 0 15px 0; padding-bottom: 8px; border-bottom: 2px solid #e2e8f0; font-size: 20px; }}
        .report-content {{ background: #f7fafc; padding: 20px; border-radius: 8px; margin: 15px 0; line-height: 1.8; }}
        .todo-content {{ background: #f0fff4; padding: 20px; border-radius: 8px; margin: 15px 0; border-left: 4px solid #48bb78; }}
        .content-item {{ background: #f7fafc; padding: 15px; margin: 10px 0; border-radius: 5px; border-left: 4px solid #4299e1; }}
        .content-item h4 {{ margin: 0 0 8px 0; color: #2d3748; }}
        .content-item p {{ margin: 5px 0; }}
        .footer {{ background: #edf2f7; padding: 20px; text-align: center; color: #666; font-size: 14px; }}
        .footer p {{ margin: 8px 0; }}
        a {{ color: #4299e1; text-decoration: none; }}
        a:hover {{ text-decoration: underline; }}
        .emoji {{ font-size: 1.2em; }}
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1><span class="emoji">🤖</span> AI Daily Brief</h1>
            <p>{datetime.now().strftime('%Y年%m月%d日')} | 为您的AI发展之路保驾护航</p>
        </div>
        
        <div class="section">
            <h2><span class="emoji">📊</span> 今日AI概览</h2>
            <div class="report-content">
                {report_content.replace('\n', '<br>')}
            </div>
        </div>
        
        <div class="section">
            <h2><span class="emoji">✅</span> 今日行动清单</h2>
            <div class="todo-content">
                {todo_content.replace('\n', '<br>')}
            </div>
        </div>
        
        <div class="section">
            <h2><span class="emoji">🔥</span> 热门内容</h2>
            {content_html}
        </div>
        
        <div class="footer">
            <p><strong>📧 反馈方式</strong></p>
            <p>完成任务后，请回复此邮件告知完成情况，格式如下：</p>
            <p style="background: white; padding: 10px; border-radius: 5px; font-family: monospace; text-align: left; max-width: 400px; margin: 10px auto;">
完成任务：[任务编号]<br>
评分：[1-5星]<br>  
反馈：[您的想法]
            </p>
            <p style="margin-top: 20px;">💡 系统将根据您的反馈自动优化推荐内容</p>
            <p style="color: #999; font-size: 12px; margin-top: 20px;">
                此邮件由AI智能工作流自动生成 | 
                <a href="mailto:{self.config.SMTP_USER}?subject=取消订阅AI日报">取消订阅</a>
            </p>
        </div>
    </div>
</body>
</html>
"""
        return html_template

class FeedbackProcessor:
    """反馈处理类"""
    
    def __init__(self, config: Config):
        self.config = config
        self.db = DatabaseManager(config)
    
    def process_email_feedback(self, email_content: str, user_id: str = 'default') -> Dict:
        """处理邮件反馈"""
        feedback_data = {
            'user_id': user_id,
            'date': datetime.now().date(),
            'completed_tasks': [],
            'ratings': {},
            'preferences': {},
            'comments': email_content
        }
        
        # 解析邮件内容中的结构化反馈
        lines = email_content.strip().split('\n')
        current_task = None
        
        for line in lines:
            line = line.strip()
            if line.startswith('完成任务：'):
                task_id = line.replace('完成任务：', '').strip()
                current_task = task_id
                feedback_data['completed_tasks'].append({
                    'task_id': task_id,
                    'completed_at': datetime.now().isoformat()
                })
            elif line.startswith('评分：') and current_task:
                rating_text = line.replace('评分：', '').strip()
                # 提取数字评分
                import re
                rating_match = re.search(r'(\d+)', rating_text)
                if rating_match:
                    rating = int(rating_match.group(1))
                    feedback_data['ratings'][current_task] = min(5, max(1, rating))
        
        return feedback_data
    
    def save_feedback(self, feedback_data: Dict) -> bool:
        """保存反馈数据"""
        try:
            query = """
            INSERT INTO user_feedback (date, user_id, completed_tasks, ratings, preferences, comments)
            VALUES (%s, %s, %s, %s, %s, %s)
            """
            params = (
                feedback_data['date'],
                feedback_data['user_id'],
                json.dumps(feedback_data['completed_tasks']),
                json.dumps(feedback_data['ratings']),
                json.dumps(feedback_data['preferences']),
                feedback_data['comments']
            )
            
            self.db.execute_query(query, params)
            
            # 更新用户偏好权重
            self._update_user_preferences(feedback_data)
            
            logger.info("反馈数据保存成功")
            return True
            
        except Exception as e:
            logger.error(f"反馈数据保存失败: {e}")
            return False
    
    def _update_user_preferences(self, feedback_data: Dict):
        """根据反馈更新用户偏好"""
        user_id = feedback_data['user_id']
        
        # 根据完成的任务和评分调整偏好
        for completed_task in feedback_data['completed_tasks']:
            task_id = completed_task.get('task_id')
            rating = feedback_data['ratings'].get(task_id, 3)
            
            # 获取任务相关的关键词
            task_query = """
            SELECT related_content_ids FROM todo_tasks 
            WHERE id = %s AND user_id = %s
            """
            task_result = self.db.execute_query(task_query, (task_id, user_id))
            
            if task_result and task_result[0]['related_content_ids']:
                content_ids = task_result[0]['related_content_ids']
                
                # 获取相关内容的关键词
                content_query = """
                SELECT keywords FROM raw_content WHERE id = ANY(%s)
                """
                content_results = self.db.execute_query(content_query, (content_ids,))
                
                # 提取所有关键词
                all_keywords = []
                for result in content_results:
                    if result['keywords']:
                        keywords = json.loads(result['keywords']) if isinstance(result['keywords'], str) else result['keywords']
                        all_keywords.extend(keywords)
                
                # 根据评分调整权重
                weight_adjustment = (rating - 3) * 0.2  # -0.4 到 +0.4 的调整
                
                if all_keywords and weight_adjustment != 0:
                    # 调用存储过程更新偏好
                    self.db.execute_query(
                        "SELECT update_user_preferences(%s, %s, %s)",
                        (user_id, all_keywords, weight_adjustment)
                    )

class TrendAnalyzer:
    """趋势分析类"""
    
    def __init__(self, config: Config):
        self.config = config
        self.db = DatabaseManager(config)
    
    def analyze_daily_trends(self) -> Dict:
        """分析每日趋势"""
        # 调用数据库存储过程计算趋势
        self.db.execute_query("SELECT calculate_daily_trends()")
        
        # 获取今日趋势数据
        trend_query = """
        SELECT keyword, mention_count, importance_trend, weekly_change, monthly_change
        FROM trend_analysis 
        WHERE date = CURRENT_DATE 
        ORDER BY mention_count DESC, importance_trend DESC
        LIMIT 20
        """
        
        trends = self.db.execute_query(trend_query)
        
        return {
            'date': datetime.now().date().isoformat(),
            'trending_keywords': trends,
            'summary': self._generate_trend_summary(trends)
        }
    
    def _generate_trend_summary(self, trends: List[Dict]) -> Dict:
        """生成趋势摘要"""
        if not trends:
            return {'hot_topics': [], 'emerging_topics': [], 'declining_topics': []}
        
        hot_topics = [t for t in trends[:5] if t['mention_count'] >= 5]
        emerging_topics = [t for t in trends if t.get('weekly_change', 0) > 50]
        declining_topics = [t for t in trends if t.get('weekly_change', 0) < -30]
        
        return {
            'hot_topics': [t['keyword'] for t in hot_topics],
            'emerging_topics': [t['keyword'] for t in emerging_topics[:3]],
            'declining_topics': [t['keyword'] for t in declining_topics[:3]]
        }
    
    def get_user_personalized_content(self, user_id: str = 'default', limit: int = 20) -> List[Dict]:
        """获取用户个性化内容"""
        query = """
        SELECT 
            id, title, source, description, url, published_at, 
            keywords, importance_score, final_score
        FROM user_content_weights
        ORDER BY final_score DESC
        LIMIT %s
        """
        
        results = self.db.execute_query(query, (limit,))
        return results

# 主工作流协调器
class AIIntelligenceWorkflow:
    """AI信息聚合主工作流"""
    
    def __init__(self, config_path: str = None):
        self.config = Config()
        self.content_processor = ContentProcessor(self.config)
        self.report_generator = ReportGenerator(self.config)
        self.email_sender = EmailSender(self.config)
        self.feedback_processor = FeedbackProcessor(self.config)
        self.trend_analyzer = TrendAnalyzer(self.config)
        self.db = DatabaseManager(self.config)
    
    def run_daily_workflow(self, recipient_email: str, user_goals: Dict = None):
        """运行每日工作流"""
        logger.info("开始执行每日AI信息聚合工作流")
        
        try:
            # 1. 获取今日个性化内容
            content_list = self.trend_analyzer.get_user_personalized_content(limit=50)
            logger.info(f"获取到 {len(content_list)} 条个性化内容")
            
            if not content_list:
                logger.warning("未获取到内容，工作流终止")
                return False
            
            # 2. 生成日报
            report_content = self.report_generator.generate_daily_report(content_list)
            
            # 3. 生成Todo清单
            user_goals = user_goals or {
                'business': '探索AI在各行业的商业应用，识别投资和创业机会',
                'technical': '保持对最新AI技术的了解，提升AI工具使用能力'
            }
            todo_content = self.report_generator.generate_todo_list(content_list, user_goals)
            
            # 4. 发送邮件
            email_success = self.email_sender.send_daily_report(
                report_content, todo_content, recipient_email, content_list
            )
            
            # 5. 保存报告数据
            if email_success:
                self._save_daily_report(content_list, report_content, todo_content)
                
            # 6. 分析趋势
            trend_data = self.trend_analyzer.analyze_daily_trends()
            logger.info(f"趋势分析完成: {trend_data['summary']}")
            
            logger.info("每日工作流执行完成")
            return True
            
        except Exception as e:
            logger.error(f"工作流执行失败: {e}")
            return False
    
    def process_feedback(self, feedback_content: str, user_id: str = 'default') -> bool:
        """处理用户反馈"""
        try:
            feedback_data = self.feedback_processor.process_email_feedback(feedback_content, user_id)
            return self.feedback_processor.save_feedback(feedback_data)
        except Exception as e:
            logger.error(f"反馈处理失败: {e}")
            return False
    
    def _save_daily_report(self, content_list: List[Dict], report_content: str, todo_content: str):
        """保存每日报告"""
        try:
            # 提取热门关键词
            all_keywords = []
            for item in content_list[:10]:
                keywords = item.get('keywords', [])
                if isinstance(keywords, str):
                    keywords = json.loads(keywords)
                all_keywords.extend(keywords)
            
            top_keywords = list(set(all_keywords))[:20]  # 去重并取前20个
            
            query = """
            INSERT INTO daily_reports (date, content_count, top_keywords, report_data, todo_data, email_sent, email_sent_at)
            VALUES (%s, %s, %s, %s, %s, %s, %s)
            ON CONFLICT (date) DO UPDATE SET
                content_count = EXCLUDED.content_count,
                top_keywords = EXCLUDED.top_keywords,
                report_data = EXCLUDED.report_data,
                todo_data = EXCLUDED.todo_data,
                email_sent = EXCLUDED.email_sent,
                email_sent_at = EXCLUDED.email_sent_at
            """
            
            params = (
                datetime.now().date(),
                len(content_list),
                json.dumps(top_keywords),
                json.dumps({'content': report_content}),
                json.dumps({'content': todo_content}),
                True,
                datetime.now()
            )
            
            self.db.execute_query(query, params)
            logger.info("每日报告保存成功")
            
        except Exception as e:
            logger.error(f"每日报告保存失败: {e}")

# 命令行工具
if __name__ == "__main__":
    import argparse
    
    parser = argparse.ArgumentParser(description='AI信息聚合系统')
    parser.add_argument('--action', choices=['daily', 'feedback', 'trends'], required=True,
                       help='执行的操作类型')
    parser.add_argument('--email', help='接收日报的邮箱地址')
    parser.add_argument('--feedback', help='反馈内容')
    parser.add_argument('--user-id', default='default', help='用户ID')
    
    args = parser.parse_args()
    
    workflow = AIIntelligenceWorkflow()
    
    if args.action == 'daily':
        if not args.email:
            print("错误: 需要指定邮箱地址 --email")
            exit(1)
        success = workflow.run_daily_workflow(args.email)
        print("每日工作流执行成功" if success else "每日工作流执行失败")
    
    elif args.action == 'feedback':
        if not args.feedback:
            print("错误: 需要提供反馈内容 --feedback")
            exit(1)
        success = workflow.process_feedback(args.feedback, args.user_id)
        print("反馈处理成功" if success else "反馈处理失败")
    
    elif args.action == 'trends':
        trends = workflow.trend_analyzer.analyze_daily_trends()
        print("趋势分析结果:")
        print(json.dumps(trends, ensure_ascii=False, indent=2))
