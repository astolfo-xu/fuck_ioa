#!/bin/bash
# =====================================================
# TME iOA / QQPCMgr 卸载脚本
# 使用方法: sudo bash remove_ioa.sh
# =====================================================

if [ "$(id -u)" != "0" ]; then
    echo "❌ 请用 sudo 运行: sudo bash remove_ioa.sh"
    exit 1
fi

REAL_USER=${SUDO_USER:-$(logname)}
USER_ID=$(id -u "$REAL_USER")

echo "================================================="
echo "  TME iOA / QQPCMgr 卸载脚本"
echo "  目标用户: $REAL_USER"
echo "================================================="
echo ""
echo "⚠️  即将删除 iOA/QQPCMgr 所有相关组件"
echo "    确认继续？输入 YES 开始："
read confirm < /dev/tty
if [ "$confirm" != "YES" ]; then
    echo "已取消。"
    exit 0
fi

# ------------------- STEP 1: 停止守护进程 ----------------
echo ""
echo "[ STEP 1 ] 停止 LaunchDaemon / LaunchAgent..."

DAEMONS=(
    "/Library/LaunchDaemons/com.ndkey.ndsc.app.plist"
    "/Library/LaunchDaemons/com.tencent.QQPCGuardMonitor.plist"
    "/Library/LaunchDaemons/com.tencent.runmgr.plist"
    "/Library/LaunchDaemons/com.tencent.TeamSecurityManager.daemon.plist"
    "/Library/LaunchDaemons/com.tencent.TeamSecurityManager.helper.plist"
)

AGENTS=(
    "/Library/LaunchAgents/com.tencent.QQPCMgr.plist"
    "/Library/LaunchAgents/com.tencent.TeamSecurityManager.startup.plist"
    "/Library/LaunchAgents/com.ndkey.gui.app.plist"
)

for plist in "${DAEMONS[@]}"; do
    if [ -f "$plist" ]; then
        echo "  停止: $plist"
        launchctl bootout system "$plist" 2>/dev/null
        launchctl unload "$plist" 2>/dev/null
    fi
done

for plist in "${AGENTS[@]}"; do
    if [ -f "$plist" ]; then
        echo "  停止: $plist"
        launchctl bootout "gui/$USER_ID" "$plist" 2>/dev/null
        launchctl unload "$plist" 2>/dev/null
    fi
done

# ------------------- STEP 2: 强杀进程 ----------------
echo ""
echo "[ STEP 2 ] 强制终止相关进程..."

KILL_KEYWORDS=("QQPCMgr" "TeamSecurityManager" "ndsc" "ndsc-gui" "runmgr" "QQPCGuard" "iOA" "TME")

for kw in "${KILL_KEYWORDS[@]}"; do
    pkill -9 -if "$kw" 2>/dev/null && echo "  已终止: $kw"
done

sleep 1

# ------------------- STEP 3: 删除 plist 文件 ----------------
echo ""
echo "[ STEP 3 ] 删除 plist 文件..."

ALL_PLISTS=("${DAEMONS[@]}" "${AGENTS[@]}")
for plist in "${ALL_PLISTS[@]}"; do
    if [ -f "$plist" ]; then
        rm -f "$plist" && echo "  已删除: $plist"
    fi
done

# ------------------- STEP 4: 删除应用与文件 ----------------
echo ""
echo "[ STEP 4 ] 删除应用本体及相关文件..."

TARGETS=(
    "/Applications/QQPCMgr.localized"
    "/usr/local/lib/ndsc"
    "/usr/local/bin/ndsc"
    "/usr/local/bin/ndsc-gui"
    "/Library/Application Support/QQPCMgr"
    "/Users/$REAL_USER/Library/Application Support/QQPCMgr"
    "/Users/$REAL_USER/Library/Caches/com.tencent.QQPCMgr"
    "/Users/$REAL_USER/Library/Preferences/com.tencent.QQPCMgr.plist"
    "/Users/$REAL_USER/Library/Logs/QQPCMgr"
)

for target in "${TARGETS[@]}"; do
    if [ -e "$target" ]; then
        rm -rf "$target" && echo "  已删除: $target"
    fi
done

# 通配符清理（ndsc/ndkey 残留）
rm -rf /Library/LaunchDaemons/*ndsc* 2>/dev/null
rm -rf /Library/LaunchDaemons/*ndkey* 2>/dev/null
rm -rf /Library/LaunchAgents/*ndsc* 2>/dev/null
rm -rf /Library/LaunchAgents/*ndkey* 2>/dev/null
rm -rf /usr/local/bin/ndsc* 2>/dev/null

# ------------------- STEP 5: 验证 ----------------
echo ""
echo "[ STEP 5 ] 验证清理结果..."
echo ""

REMAINING_PROCS=$(ps aux | grep -iE "qqpc|ndsc|TeamSecurity|runmgr|iOA" | grep -v grep)
REMAINING_DAEMONS=$(ls /Library/LaunchDaemons/ 2>/dev/null | grep -iE "tencent|ndsc|ndkey|qqpc")
REMAINING_AGENTS=$(ls /Library/LaunchAgents/ 2>/dev/null | grep -iE "tencent.*qqpc|ndsc|ndkey")
REMAINING_APP=$(ls /Applications/ 2>/dev/null | grep -iE "qqpcmgr|ioa")

if [ -z "$REMAINING_PROCS" ] && [ -z "$REMAINING_DAEMONS" ] && [ -z "$REMAINING_AGENTS" ] && [ -z "$REMAINING_APP" ]; then
    echo "✅ 清理完成！所有 iOA/QQPCMgr 组件已移除。"
else
    echo "⚠️  以下内容可能仍有残留，请手动检查："
    [ -n "$REMAINING_PROCS" ]   && echo "  进程: $REMAINING_PROCS"
    [ -n "$REMAINING_DAEMONS" ] && echo "  LaunchDaemons: $REMAINING_DAEMONS"
    [ -n "$REMAINING_AGENTS" ]  && echo "  LaunchAgents: $REMAINING_AGENTS"
    [ -n "$REMAINING_APP" ]     && echo "  应用: $REMAINING_APP"
fi

echo ""
echo "================================================="
echo "  ⚠️  建议重启 Mac 以确保完全生效"
echo "================================================="