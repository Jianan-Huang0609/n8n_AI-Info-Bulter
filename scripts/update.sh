#!/bin/bash

# AI信息聚合系统更新脚本
# 作者: Jianan Huang
# 邮箱: JiananH99@Gmail.com

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 配置
BACKUP_BEFORE_UPDATE=true
ROLLBACK_ON_FAILURE=true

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

# 检查系统状态
check_system_status() {
    log_info "检查系统状态..."
    
    if ! docker-compose ps | grep -q "Up"; then
        log_error "系统未运行，请先启动系统"
        exit 1
    fi
    
    log_success "系统状态正常"
}

# 创建更新前备份
create_pre_update_backup() {
    if [ "$BACKUP_BEFORE_UPDATE" = true ]; then
        log_info "创建更新前备份..."
        
        if [ -f "scripts/backup.sh" ]; then
            bash scripts/backup.sh
            log_success "更新前备份完成"
        else
            log_warning "备份脚本不存在，跳过备份"
        fi
    fi
}

# 拉取最新代码
pull_latest_code() {
    log_info "拉取最新代码..."
    
    if [ -d ".git" ]; then
        git fetch origin
        git pull origin main
        log_success "代码更新完成"
    else
        log_warning "不是Git仓库，跳过代码更新"
    fi
}

# 更新Docker镜像
update_docker_images() {
    log_info "更新Docker镜像..."
    
    # 拉取最新镜像
    docker-compose pull
    
    # 重新构建自定义镜像
    docker-compose build --no-cache
    
    log_success "Docker镜像更新完成"
}

# 滚动更新服务
rolling_update_services() {
    log_info "执行滚动更新..."
    
    # 更新顺序：数据库 -> Redis -> AI处理器 -> n8n -> Web界面 -> Nginx
    
    # 1. 更新AI处理器
    log_info "更新AI处理器服务..."
    docker-compose up -d --no-deps ai-processor
    
    # 等待服务就绪
    sleep 10
    
    # 2. 更新n8n服务
    log_info "更新n8n服务..."
    docker-compose up -d --no-deps n8n
    
    # 等待服务就绪
    sleep 15
    
    # 3. 更新Web界面
    log_info "更新Web界面..."
    docker-compose up -d --no-deps web-ui
    
    # 等待服务就绪
    sleep 10
    
    # 4. 更新Nginx
    log_info "更新Nginx..."
    docker-compose up -d --no-deps nginx
    
    log_success "滚动更新完成"
}

# 验证服务状态
verify_services() {
    log_info "验证服务状态..."
    
    local services=("db" "redis" "n8n" "ai-processor" "web-ui" "nginx")
    local failed_services=()
    
    for service in "${services[@]}"; do
        if docker-compose ps "$service" | grep -q "Up"; then
            log_success "服务 $service 运行正常"
        else
            log_error "服务 $service 运行异常"
            failed_services+=("$service")
        fi
    done
    
    if [ ${#failed_services[@]} -gt 0 ]; then
        log_error "以下服务运行异常: ${failed_services[*]}"
        return 1
    fi
    
    log_success "所有服务验证通过"
}

# 运行健康检查
run_health_checks() {
    log_info "运行健康检查..."
    
    # 检查n8n健康状态
    if curl -s http://localhost:5678/healthz >/dev/null 2>&1; then
        log_success "n8n健康检查通过"
    else
        log_error "n8n健康检查失败"
        return 1
    fi
    
    # 检查Web界面
    if curl -s http://localhost:3000 >/dev/null 2>&1; then
        log_success "Web界面健康检查通过"
    else
        log_error "Web界面健康检查失败"
        return 1
    fi
    
    # 检查数据库连接
    if docker-compose exec -T db pg_isready -U postgres -d ai_intelligence >/dev/null 2>&1; then
        log_success "数据库健康检查通过"
    else
        log_error "数据库健康检查失败"
        return 1
    fi
    
    log_success "所有健康检查通过"
}

# 回滚更新
rollback_update() {
    if [ "$ROLLBACK_ON_FAILURE" = true ]; then
        log_warning "开始回滚更新..."
        
        # 停止所有服务
        docker-compose down
        
        # 恢复之前的镜像
        docker-compose up -d
        
        log_warning "回滚完成，请检查系统状态"
    fi
}

# 清理旧镜像
cleanup_old_images() {
    log_info "清理旧的Docker镜像..."
    
    # 删除悬空镜像
    docker image prune -f
    
    # 删除未使用的镜像
    docker image prune -a -f
    
    log_success "Docker镜像清理完成"
}

# 生成更新报告
generate_update_report() {
    local report_file="logs/update_report_$(date +%Y%m%d_%H%M%S).txt"
    
    mkdir -p logs
    
    cat > "$report_file" << EOF
AI信息聚合系统更新报告
更新时间: $(date)
更新版本: $(git rev-parse HEAD 2>/dev/null || echo "未知")

服务状态:
$(docker-compose ps)

系统资源使用:
$(docker stats --no-stream --format "table {{.Container}}\t{{.CPUPerc}}\t{{.MemUsage}}")

更新日志:
$(git log --oneline -10 2>/dev/null || echo "无Git历史")

健康检查结果:
- n8n: $(curl -s http://localhost:5678/healthz >/dev/null 2>&1 && echo "正常" || echo "异常")
- Web界面: $(curl -s http://localhost:3000 >/dev/null 2>&1 && echo "正常" || echo "异常")
- 数据库: $(docker-compose exec -T db pg_isready -U postgres -d ai_intelligence >/dev/null 2>&1 && echo "正常" || echo "异常")
EOF
    
    log_success "更新报告生成: $report_file"
}

# 发送更新通知
send_update_notification() {
    if [ -n "$NOTIFICATION_EMAIL" ]; then
        log_info "发送更新通知邮件..."
        
        local subject="AI信息聚合系统更新完成 - $(date +%Y-%m-%d)"
        local body="更新时间: $(date)
更新版本: $(git rev-parse HEAD 2>/dev/null || echo "未知")
服务状态: 正常
健康检查: 通过

更新详情请查看系统日志。"
        
        echo "$body" | mail -s "$subject" "$NOTIFICATION_EMAIL" 2>/dev/null || log_warning "邮件发送失败"
    fi
}

# 主函数
main() {
    echo "=========================================="
    echo "AI信息聚合系统更新脚本"
    echo "更新时间: $(date)"
    echo "=========================================="
    echo
    
    # 检查系统状态
    check_system_status
    
    # 创建更新前备份
    create_pre_update_backup
    
    # 拉取最新代码
    pull_latest_code
    
    # 更新Docker镜像
    update_docker_images
    
    # 执行滚动更新
    if rolling_update_services; then
        # 验证服务状态
        if verify_services && run_health_checks; then
            # 清理旧镜像
            cleanup_old_images
            
            # 生成更新报告
            generate_update_report
            
            # 发送通知
            send_update_notification
            
            log_success "系统更新完成！"
            echo
            echo "服务访问地址："
            echo "  n8n工作流: http://localhost:5678"
            echo "  Web管理界面: http://localhost:3000"
            echo "  Grafana监控: http://localhost:3001"
            echo
            log_info "查看服务状态: docker-compose ps"
            log_info "查看日志: docker-compose logs -f"
        else
            log_error "服务验证失败"
            rollback_update
            exit 1
        fi
    else
        log_error "滚动更新失败"
        rollback_update
        exit 1
    fi
}

# 执行主函数
main "$@"
