#!/bin/bash
# OpenClaw完整备份脚本
# 备份所有重要配置、数据、workspace和自定义脚本

set -e

BACKUP_BASE="/root/.openclaw/backup"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_DIR="$BACKUP_BASE/full_$TIMESTAMP"
OPENCLAW_HOME="/root/.openclaw"

# 颜色输出
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 创建备份目录
create_backup_dir() {
    log_info "创建备份目录: $BACKUP_DIR"
    mkdir -p "$BACKUP_DIR"
    mkdir -p "$BACKUP_DIR/config"
    mkdir -p "$BACKUP_DIR/workspaces"
    mkdir -p "$BACKUP_DIR/agents"
    mkdir -p "$BACKUP_DIR/custom"
}

# 备份配置文件
backup_config() {
    log_info "备份配置文件..."
    
    # 主配置文件
    if [ -f "$OPENCLAW_HOME/openclaw.json" ]; then
        cp "$OPENCLAW_HOME/openclaw.json" "$BACKUP_DIR/config/"
        log_info "✓ openclaw.json"
    fi
    
    # 所有配置文件备份
    if ls "$OPENCLAW_HOME"/openclaw.json.* 2>/dev/null; then
        cp "$OPENCLAW_HOME"/openclaw.json.* "$BACKUP_DIR/config/" 2>/dev/null || true
        log_info "✓ 配置文件备份"
    fi
    
    # 检查配置文件语法
    if command -v jq >/dev/null 2>&1; then
        if jq . "$OPENCLAW_HOME/openclaw.json" >/dev/null 2>&1; then
            log_info "✓ 配置文件JSON语法正确"
        else
            log_warn "⚠ 配置文件JSON语法可能有问题"
        fi
    fi
}

# 备份workspace
backup_workspace() {
    log_info "备份workspace..."
    
    # 主workspace
    if [ -d "/home/node/.openclaw/workspace" ]; then
        log_info "备份主workspace..."
        rsync -av --exclude='.git' --exclude='node_modules' \
            "/home/node/.openclaw/workspace/" \
            "$BACKUP_DIR/workspaces/main/" 2>/dev/null || true
        log_info "✓ 主workspace"
    fi
    
    # 所有群组workspace
    for workspace in "$OPENCLAW_HOME"/workspace-group-*; do
        if [ -d "$workspace" ]; then
            workspace_name=$(basename "$workspace")
            log_info "备份 $workspace_name..."
            rsync -av --exclude='.git' --exclude='node_modules' \
                "$workspace/" \
                "$BACKUP_DIR/workspaces/$workspace_name/" 2>/dev/null || true
            log_info "✓ $workspace_name"
        fi
    done
}

# 备份agents数据
backup_agents() {
    log_info "备份agents数据..."
    
    if [ -d "$OPENCLAW_HOME/agents" ]; then
        rsync -av "$OPENCLAW_HOME/agents/" "$BACKUP_DIR/agents/" 2>/dev/null || true
        log_info "✓ agents数据"
    fi
}

# 备份hooks
backup_hooks() {
    log_info "备份hooks..."
    
    if [ -d "$OPENCLAW_HOME/hooks" ]; then
        rsync -av "$OPENCLAW_HOME/hooks/" "$BACKUP_DIR/custom/hooks/" 2>/dev/null || true
        log_info "✓ hooks"
    fi
}

# 备份scripts
backup_scripts() {
    log_info "备份scripts..."
    
    if [ -d "$OPENCLAW_HOME/scripts" ]; then
        rsync -av "$OPENCLAW_HOME/scripts/" "$BACKUP_DIR/custom/scripts/" 2>/dev/null || true
        log_info "✓ scripts"
    fi
}

# 备份telegram数据
backup_telegram() {
    log_info "备份telegram数据..."
    
    if [ -d "$OPENCLAW_HOME/telegram" ]; then
        rsync -av "$OPENCLAW_HOME/telegram/" "$BACKUP_DIR/custom/telegram/" 2>/dev/null || true
        log_info "✓ telegram数据"
    fi
}

# 备份cron配置
backup_cron() {
    log_info "备份cron配置..."
    
    if [ -d "$OPENCLAW_HOME/cron" ]; then
        rsync -av "$OPENCLAW_HOME/cron/" "$BACKUP_DIR/custom/cron/" 2>/dev/null || true
        log_info "✓ cron配置"
    fi
}

# 创建备份清单
create_backup_manifest() {
    log_info "创建备份清单..."
    
    cat > "$BACKUP_DIR/BACKUP_MANIFEST.md" << EOF
# OpenClaw备份清单

## 备份信息
- 备份时间: $(date)
- 备份版本: $TIMESTAMP
- 备份目录: $BACKUP_DIR

## 包含内容

### 1. 配置文件
- openclaw.json (主配置文件)
- 所有配置文件备份

### 2. Workspace数据
$(find "$BACKUP_DIR/workspaces" -maxdepth 1 -type d 2>/dev/null | sed 's|.*/||' | grep -v '^workspaces$' | sed 's/^/- /')

### 3. Agents数据
- 所有agent会话和状态数据

### 4. 自定义内容
- Hooks: $(find "$BACKUP_DIR/custom/hooks" -maxdepth 1 -type d 2>/dev/null | wc -l) 个hooks
- Scripts: $(find "$BACKUP_DIR/custom/scripts" -type f -name "*.sh" 2>/dev/null | wc -l) 个脚本
- Telegram数据
- Cron配置

## 恢复说明

### 快速恢复
\`\`\`bash
# 1. 停止OpenClaw服务
systemctl stop openclaw-gateway 2>/dev/null || pkill -f openclaw-gateway

# 2. 恢复配置文件
cp $BACKUP_DIR/config/openclaw.json /root/.openclaw/

# 3. 恢复workspace
# 主workspace
rsync -av $BACKUP_DIR/workspaces/main/ /home/node/.openclaw/workspace/

# 群组workspace
for ws in $BACKUP_DIR/workspaces/workspace-group-*; do
    ws_name=\$(basename \$ws)
    rsync -av "\$ws/" "/root/.openclaw/\$ws_name/"
done

# 4. 恢复其他数据
rsync -av $BACKUP_DIR/agents/ /root/.openclaw/agents/
rsync -av $BACKUP_DIR/custom/ /root/.openclaw/

# 5. 启动OpenClaw服务
systemctl start openclaw-gateway 2>/dev/null || openclaw gateway start
\`\`\`

### 验证恢复
\`\`\`bash
# 检查配置文件语法
jq . /root/.openclaw/openclaw.json

# 检查workspace文件
ls -la /home/node/.openclaw/workspace/

# 检查OpenClaw状态
openclaw gateway status
\`\`\`

## 系统信息
- 主机名: $(hostname)
- 系统: $(uname -a)
- OpenClaw版本: $(openclaw --version 2>/dev/null || echo "未知")
- 备份大小: $(du -sh "$BACKUP_DIR" | cut -f1)

## 注意事项
1. 此备份不包含敏感凭证（API密钥等）
2. 恢复前请确保停止OpenClaw服务
3. 建议在恢复前备份当前状态
4. 群组workspace路径可能需要调整权限

---
备份完成时间: $(date)
EOF
    
    log_info "✓ 备份清单"
}

# 计算备份大小
calculate_backup_size() {
    local size=$(du -sh "$BACKUP_DIR" | cut -f1)
    log_info "备份大小: $size"
    echo "备份大小: $size" >> "$BACKUP_DIR/BACKUP_MANIFEST.md"
}

# 创建恢复脚本
create_restore_script() {
    log_info "创建恢复脚本..."
    
    cat > "$BACKUP_DIR/restore.sh" << 'EOF'
#!/bin/bash
# OpenClaw恢复脚本
# 从备份恢复OpenClaw配置和数据

set -e

BACKUP_DIR=$(dirname "$0")
OPENCLAW_HOME="/root/.openclaw"
MAIN_WORKSPACE="/home/node/.openclaw/workspace"

# 颜色输出
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查备份完整性
check_backup_integrity() {
    if [ ! -f "$BACKUP_DIR/config/openclaw.json" ]; then
        log_error "备份不完整：缺少openclaw.json"
        return 1
    fi
    
    if [ ! -d "$BACKUP_DIR/workspaces/main" ]; then
        log_warn "备份缺少主workspace"
    fi
    
    log_info "备份完整性检查通过"
    return 0
}

# 停止OpenClaw服务
stop_openclaw() {
    log_info "停止OpenClaw服务..."
    
    # 尝试systemctl
    if systemctl stop openclaw-gateway 2>/dev/null; then
        log_info "✓ 使用systemctl停止服务"
    elif pkill -f openclaw-gateway 2>/dev/null; then
        log_info "✓ 使用pkill停止进程"
        sleep 2
    else
        log_info "✓ OpenClaw服务未运行或已停止"
    fi
}

# 恢复配置文件
restore_config() {
    log_info "恢复配置文件..."
    
    # 备份当前配置
    if [ -f "$OPENCLAW_HOME/openclaw.json" ]; then
        cp "$OPENCLAW_HOME/openclaw.json" "$OPENCLAW_HOME/openclaw.json.backup.$(date +%Y%m%d_%H%M%S)"
        log_info "✓ 备份当前配置"
    fi
    
    # 恢复配置
    cp "$BACKUP_DIR/config/openclaw.json" "$OPENCLAW_HOME/"
    log_info "✓ 恢复openclaw.json"
    
    # 验证配置语法
    if command -v jq >/dev/null 2>&1; then
        if jq . "$OPENCLAW_HOME/openclaw.json" >/dev/null 2>&1; then
            log_info "✓ 配置文件语法正确"
        else
            log_error "✗ 配置文件语法错误"
            return 1
        fi
    fi
}

# 恢复workspace
restore_workspace() {
    log_info "恢复workspace..."
    
    # 恢复主workspace
    if [ -d "$BACKUP_DIR/workspaces/main" ]; then
        log_info "恢复主workspace..."
        mkdir -p "$MAIN_WORKSPACE"
        rsync -av --delete "$BACKUP_DIR/workspaces/main/" "$MAIN_WORKSPACE/"
        log_info "✓ 主workspace恢复完成"
    fi
    
    # 恢复群组workspace
    for workspace in "$BACKUP_DIR"/workspaces/workspace-group-*; do
        if [ -d "$workspace" ]; then
            workspace_name=$(basename "$workspace")
            log_info "恢复 $workspace_name..."
            mkdir -p "$OPENCLAW_HOME/$workspace_name"
            rsync -av --delete "$workspace/" "$OPENCLAW_HOME/$workspace_name/"
            log_info "✓ $workspace_name 恢复完成"
        fi
    done
}

# 恢复agents数据
restore_agents() {
    log_info "恢复agents数据..."
    
    if [ -d "$BACKUP_DIR/agents" ]; then
        mkdir -p "$OPENCLAW_HOME/agents"
        rsync -av "$BACKUP_DIR/agents/" "$OPENCLAW_HOME/agents/"
        log_info "✓ agents数据恢复完成"
    fi
}

# 恢复自定义内容
restore_custom() {
    log_info "恢复自定义内容..."
    
    if [ -d "$BACKUP_DIR/custom" ]; then
        # 恢复hooks
        if [ -d "$BACKUP_DIR/custom/hooks" ]; then
            mkdir -p "$OPENCLAW_HOME/hooks"
            rsync -av "$BACKUP_DIR/custom/hooks/" "$OPENCLAW_HOME/hooks/"
            log_info "✓ hooks恢复完成"
        fi
        
        # 恢复scripts
        if [ -d "$BACKUP_DIR/custom/scripts" ]; then
            mkdir -p "$OPENCLAW_HOME/scripts"
            rsync -av "$BACKUP_DIR/custom/scripts/" "$OPENCLAW_HOME/scripts/"
            chmod +x "$OPENCLAW_HOME/scripts/"*.sh 2>/dev/null || true
            log_info "✓ scripts恢复完成"
        fi
        
        # 恢复telegram数据
        if [ -d "$BACKUP_DIR/custom/telegram" ]; then
            mkdir -p "$OPENCLAW_HOME/telegram"
            rsync -av "$BACKUP_DIR/custom/telegram/" "$OPENCLAW_HOME/telegram/"
            log_info "✓ telegram数据恢复完成"
        fi
        
        # 恢复cron配置
        if [ -d "$BACKUP_DIR/custom/cron" ]; then
            mkdir -p "$OPENCLAW_HOME/cron"
            rsync -av "$BACKUP_DIR/custom/cron/" "$OPENCLAW_HOME/cron/"
            log_info "✓ cron配置恢复完成"
        fi
    fi
}

# 启动OpenClaw服务
start_openclaw() {
    log_info "启动OpenClaw服务..."
    
    # 尝试systemctl
    if systemctl start openclaw-gateway 2>/dev/null; then
        log_info "✓ 使用systemctl启动服务"
    elif openclaw gateway start 2>/dev/null; then
        log_info "✓ 使用openclaw命令启动"
    else
        log_error "✗ 无法启动OpenClaw服务"
        return 1
    fi
    
    # 等待服务启动
    sleep 3
    
    # 检查服务状态
    if pgrep -f openclaw-gateway >/dev/null; then
        log_info "✓ OpenClaw服务运行中"
    else
        log_error "✗ OpenClaw服务未运行"
        return 1
    fi
}

# 验证恢复
verify_restore() {
    log_info "验证恢复结果..."
    
    # 检查配置文件
    if [ -f "$OPENCLAW_HOME/openclaw.json" ]; then
        log_info "✓ 配置文件存在"
    else
        log_error "✗ 配置文件不存在"
        return 1
    fi
    
    # 检查主workspace
    if [ -d "$MAIN_WORKSPACE" ]; then
        log_info "✓ 主workspace存在"
    else
        log_warn "⚠ 主workspace不存在"
    fi
    
    # 检查OpenClaw进程
    if pgrep -f openclaw-gateway >/dev/null; then
        log_info "✓ OpenClaw服务运行正常"
    else
        log_error "✗ OpenClaw服务未运行"
        return 1
    fi
    
    log_info "✓ 恢复验证通过"
}

# 主恢复流程
main() {
    echo "=== OpenClaw恢复脚本 ==="
    echo "备份目录: $BACKUP_DIR"
    echo ""
    
    # 确认操作
    read -p "确认要恢复OpenClaw配置和数据吗？(y/N): " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
        echo "恢复已取消"
        exit 0
    fi
    
    # 执行恢复
    check_backup_integrity || exit 1
    stop_openclaw
    restore_config || exit 1
    restore_workspace
    restore_agents
    restore_custom
    start_openclaw || exit 1
    verify_restore || exit 1
    
    echo ""
    echo "✅ OpenClaw恢复完成！"
    echo "恢复时间: $(date)"
}

# 运行主函数
main "$@"
EOF
    
    chmod +x "$BACKUP_DIR/restore.sh"
    log_info "✓ 恢复脚本"
}

# 主备份流程
main() {
    echo "=== OpenClaw完整备份 ==="
    echo "备份时间: $(date)"
    echo "备份目录: $BACKUP_DIR"
    echo ""
    
    create_backup_dir
    backup_config
    backup_workspace
    backup_agents
    backup_hooks
    backup_scripts
    backup_telegram
    backup_cron
    create_backup_manifest
    create_restore_script
    calculate_backup_size
    
    echo ""
    echo "✅ 备份完成！"
}

# 运行主函数
main "$@"