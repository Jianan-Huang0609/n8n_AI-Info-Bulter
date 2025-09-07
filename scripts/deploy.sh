#!/bin/bash

# AI信息聚合系统部署脚本
# 作者: Jianan Huang
# 邮箱: JiananH99@Gmail.com

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 日志函数
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查依赖
check_dependencies() {
    log_info "检查系统依赖..."
    
    if ! command -v docker &> /dev/null; then
        log_error "Docker未安装，请先安装Docker"
        exit 1
    fi
    
    if ! command -v docker-compose &> /dev/null; then
        log_error "Docker Compose未安装，请先安装Docker Compose"
        exit 1
    fi
    
    log_success "依赖检查通过"
}

# 检查环境变量
check_env() {
    log_info "检查环境变量配置..."
    
    if [ ! -f ".env" ]; then
        log_warning ".env文件不存在，从env.example创建..."
        cp env.example .env
        log_warning "请编辑.env文件配置必要的环境变量"
        log_warning "特别是: OPENAI_API_KEY, SMTP_USER, SMTP_PASS, RECIPIENT_EMAIL"
        read -p "配置完成后按Enter继续..."
    fi
    
    # 检查必要的环境变量
    source .env
    
    if [ -z "$OPENAI_API_KEY" ] || [ "$OPENAI_API_KEY" = "sk-your-openai-api-key-here" ]; then
        log_error "请配置OPENAI_API_KEY"
        exit 1
    fi
    
    if [ -z "$RECIPIENT_EMAIL" ] || [ "$RECIPIENT_EMAIL" = "your-daily-email@example.com" ]; then
        log_error "请配置RECIPIENT_EMAIL"
        exit 1
    fi
    
    log_success "环境变量检查通过"
}

# 创建必要的目录
create_directories() {
    log_info "创建必要的目录..."
    
    mkdir -p logs
    mkdir -p data
    mkdir -p n8n/workflows
    mkdir -p n8n/credentials
    mkdir -p nginx/conf.d
    mkdir -p monitoring/grafana/dashboards
    mkdir -p monitoring/grafana/provisioning
    mkdir -p ssl
    
    log_success "目录创建完成"
}

# 构建和启动服务
deploy_services() {
    log_info "构建和启动服务..."
    
    # 停止现有服务
    docker-compose down 2>/dev/null || true
    
    # 构建镜像
    log_info "构建Docker镜像..."
    docker-compose build --no-cache
    
    # 启动服务
    log_info "启动服务..."
    docker-compose up -d
    
    log_success "服务启动完成"
}

# 等待服务就绪
wait_for_services() {
    log_info "等待服务就绪..."
    
    # 等待数据库
    log_info "等待数据库启动..."
    timeout=60
    while [ $timeout -gt 0 ]; do
        if docker-compose exec -T db pg_isready -U postgres -d ai_intelligence 2>/dev/null; then
            break
        fi
        sleep 2
        timeout=$((timeout - 2))
    done
    
    if [ $timeout -le 0 ]; then
        log_error "数据库启动超时"
        exit 1
    fi
    
    # 等待n8n
    log_info "等待n8n启动..."
    timeout=60
    while [ $timeout -gt 0 ]; do
        if curl -s http://localhost:5678/healthz >/dev/null 2>&1; then
            break
        fi
        sleep 2
        timeout=$((timeout - 2))
    done
    
    if [ $timeout -le 0 ]; then
        log_error "n8n启动超时"
        exit 1
    fi
    
    log_success "所有服务已就绪"
}

# 初始化数据库
init_database() {
    log_info "初始化数据库..."
    
    # 执行数据库初始化脚本
    docker-compose exec -T db psql -U postgres -d ai_intelligence -f /docker-entrypoint-initdb.d/01-schema.sql
    
    log_success "数据库初始化完成"
}

# 显示部署信息
show_deployment_info() {
    log_success "部署完成！"
    echo
    echo "服务访问地址："
    echo "  n8n工作流: http://localhost:5678"
    echo "  Web管理界面: http://localhost:3000"
    echo "  Grafana监控: http://localhost:3001"
    echo "  Prometheus: http://localhost:9090"
    echo
    echo "默认登录信息："
    echo "  n8n用户名: admin"
    echo "  n8n密码: admin123"
    echo "  Grafana用户名: admin"
    echo "  Grafana密码: admin123"
    echo
    echo "下一步操作："
    echo "  1. 访问n8n工作流界面导入工作流配置"
    echo "  2. 配置API凭据"
    echo "  3. 测试工作流执行"
    echo "  4. 设置定时任务"
    echo
    log_info "查看服务状态: docker-compose ps"
    log_info "查看日志: docker-compose logs -f"
    log_info "停止服务: docker-compose down"
}

# 主函数
main() {
    echo "=========================================="
    echo "AI信息聚合系统部署脚本"
    echo "作者: Jianan Huang"
    echo "=========================================="
    echo
    
    check_dependencies
    check_env
    create_directories
    deploy_services
    wait_for_services
    init_database
    show_deployment_info
}

# 执行主函数
main "$@"
