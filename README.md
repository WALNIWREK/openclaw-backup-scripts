# OpenClaw Backup Scripts

备份脚本用于保存 OpenClaw 的所有配置和工作空间数据。

## 脚本列表

### 1. backup-openclaw-enhanced (推荐)
增强版备份脚本，备份内容包括：
- OpenClaw 配置 (`~/.openclaw/`)
- 工作空间 (`~/openclaw/workspace`)
- QMD 搜索工具
- Beads 问题跟踪器
- 记忆系统
- 工具和脚本
- Cron 任务配置

**用法:**
```bash
# 默认备份到 /home/node/backup
backup-openclaw-enhanced

# 指定备份目录
backup-openclaw-enhanced -d /path/to/backup

# 创建压缩包
backup-openclaw-enhanced -c

# 完整备份（包括大文件）
backup-openclaw-enhanced -f

# 查看帮助
backup-openclaw-enhanced -h
```

### 2. backup-openclaw
基础版备份脚本。

## 安装

```bash
sudo cp backup-openclaw-enhanced /usr/local/bin/
sudo chmod +x /usr/local/bin/backup-openclaw-enhanced
```

## 自动化备份 (Cron)

每天凌晨 3 点自动备份:
```bash
0 3 * * * /usr/local/bin/backup-openclaw-enhanced -d /home/node/backup -q
```

## 恢复

从备份恢复:
```bash
# 解压备份（如果使用压缩）
tar -xzf backup-openclaw-*.tar.gz -C /

# 恢复配置
cp -r backup/config/* ~/.openclaw/
```

## License

MIT
