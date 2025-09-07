#!/bin/bash

# AI信息聚合系统备份脚本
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
BACKUP_DIR="/backup"
DATE=$(date +%Y%m%d_%H%M%S)
RETENTION_DAYS=${BACKUP_RETENTION_DAYS:-30}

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

# 创建备份目录
create_backup_dir() {
    if [ ! -d "$BACKUP_DIR" ]; then
        log_info "创建备份目录: $BACKUP_DIR"
        mkdir -p "$BACKUP_DIR"
    fi
}

# 备份数据库
backup_database() {
    log_info "备份数据库..."
    
    local db_backup_file="$BACKUP_DIR/db_backup_$DATE.sql"
    
    if docker-compose exec -T db pg_dump -U postgres ai_intelligence > "$db_backup_file"; then
        log_success "数据库备份完成: $db_backup_file"
        
        # 压缩备份文件
        gzip "$db_backup_file"
        log_success "数据库备份已压缩: ${db_backup_file}.gz"
    else
        log_error "数据库备份失败"
        return 1
    fi
}

# 备份n8n工作流
backup_n8n_workflows() {
    log_info "备份n8n工作流..."
    
    local n8n_backup_file="$BACKUP_DIR/n8n_workflows_$DATE.tar.gz"
    
    if docker-compose exec -T n8n tar -czf - /home/node/.n8n/workflows > "$n8n_backup_file"; then
        log_success "n8n工作流备份完成: $n8n_backup_file"
    else
        log_error "n8n工作流备份失败"
        return 1
    fi
}

# 备份配置文件
backup_configs() {
    log_info "备份配置文件..."
    
    local config_backup_file="$BACKUP_DIR/configs_$DATE.tar.gz"
    
    tar -czf "$config_backup_file" \
        docker-compose.yml \
        Dockerfile \
        requirements.txt \
        package.json \
        .env \
        n8n_workflow_framework.json \
        database_schema.sql \
        python_utilities.py \
        2>/dev/null || true
    
    log_success "配置文件备份完成: $config_backup_file"
}

# 备份日志文件
backup_logs() {
    log_info "备份日志文件..."
    
    local logs_backup_file="$BACKUP_DIR/logs_$DATE.tar.gz"
    
    if [ -d "logs" ] && [ "$(ls -A logs)" ]; then
        tar -czf "$logs_backup_file" logs/
        log_success "日志文件备份完成: $logs_backup_file"
    else
        log_warning "没有日志文件需要备份"
    fi
}

# 清理旧备份
cleanup_old_backups() {
    log_info "清理超过${RETENTION_DAYS}天的旧备份..."
    
    find "$BACKUP_DIR" -name "*.sql.gz" -mtime +$RETENTION_DAYS -delete 2>/dev/null || true
    find "$BACKUP_DIR" -name "*.tar.gz" -mtime +$RETENTION_DAYS -delete 2>/dev/null || true
    
    log_success "旧备份清理完成"
}

# 生成备份报告
generate_backup_report() {
    local report_file="$BACKUP_DIR/backup_report_$DATE.txt"
    
    cat > "$report_file" << EOF
AI信息聚合系统备份报告
备份时间: $(date)
备份目录: $BACKUP_DIR

备份文件列表:
$(ls -la "$BACKUP_DIR" | grep "$DATE")

备份统计:
- 数据库备份: $(ls -1 "$BACKUP_DIR"/*"$DATE"*.sql.gz 2>/dev/null | wc -l) 个文件
- 工作流备份: $(ls -1 "$BACKUP_DIR"/*"$DATE"*workflows*.tar.gz 2>/dev/null | wc -l) 个文件
- 配置备份: $(ls -1 "$BACKUP_DIR"/*"$DATE"*configs*.tar.gz 2>/dev/null | wc -l) 个文件
- 日志备份: $(ls -1 "$BACKUP_DIR"/*"$DATE"*logs*.tar.gz 2>/dev/null | wc -l) 个文件

总备份大小: $(du -sh "$BACKUP_DIR" | cut -f1)

备份保留策略: ${RETENTION_DAYS}天
下次清理时间: $(date -d "+${RETENTION_DAYS} days" 2>/dev/null || date -v+${RETENTION_DAYS}d 2>/dev/null || echo "未知")
EOF
    
    log_success "备份报告生成: $report_file"
}

# 验证备份
verify_backup() {
    log_info "验证备份文件..."
    
    local backup_files=(
        "$BACKUP_DIR/db_backup_$DATE.sql.gz"
        "$BACKUP_DIR/n8n_workflows_$DATE.tar.gz"
        "$BACKUP_DIR/configs_$DATE.tar.gz"
    )
    
    for file in "${backup_files[@]}"; do
        if [ -f "$file" ]; then
            if gzip -t "$file" 2>/dev/null || tar -tzf "$file" >/dev/null 2>&1; then
                log_success "备份文件验证通过: $(basename "$file")"
            else
                log_error "备份文件损坏: $(basename "$file")"
                return 1
            fi
        else
            log_warning "备份文件不存在: $(basename "$file")"
        fi
    done
}

# 发送备份通知
send_notification() {
    if [ -n "$NOTIFICATION_EMAIL" ]; then
        log_info "发送备份通知邮件..."
        
        local subject="AI信息聚合系统备份完成 - $DATE"
        local body="备份时间: $(date)
备份目录: $BACKUP_DIR
备份文件数量: $(ls -1 "$BACKUP_DIR"/*"$DATE"* 2>/dev/null | wc -l)
总备份大小: $(du -sh "$BACKUP_DIR" | cut -f1)

备份详情请查看: $BACKUP_DIR/backup_report_$DATE.txt"
        
        echo "$body" | mail -s "$subject" "$NOTIFICATION_EMAIL" 2>/dev/null || log_warning "邮件发送失败"
    fi
}

# 主函数
main() {
    echo "=========================================="
    echo "AI信息聚合系统备份脚本"
    echo "备份时间: $(date)"
    echo "=========================================="
    echo
    
    create_backup_dir
    backup_database
    backup_n8n_workflows
    backup_configs
    backup_logs
    cleanup_old_backups
    generate_backup_report
    verify_backup
    send_notification
    
    log_success "备份完成！"
    echo
    echo "备份位置: $BACKUP_DIR"
    echo "备份时间: $DATE"
    echo "备份报告: $BACKUP_DIR/backup_report_$DATE.txt"
    echo
    log_info "查看备份文件: ls -la $BACKUP_DIR"
    log_info "恢复数据库: gunzip -c $BACKUP_DIR/db_backup_$DATE.sql.gz | docker-compose exec -T db psql -U postgres ai_intelligence"
}

# 执行主函数
main "$@"
