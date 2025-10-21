#!/bin/bash

# macOS DMG 打包脚本
# 用法: ./build_dmg.sh

set -e  # 遇到错误立即退出

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 配置变量
APP_NAME="RSS订阅阅读器"
VERSION="1.0.0"
DMG_NAME="${APP_NAME}-${VERSION}.dmg"
TMP_DIR="dmg_temp"
BUILD_DIR="build/macos/Build/Products/Release"

echo -e "${BLUE}================================${NC}"
echo -e "${BLUE}  macOS DMG 打包工具${NC}"
echo -e "${BLUE}================================${NC}"
echo ""

# 检查是否在项目根目录
if [ ! -f "pubspec.yaml" ]; then
    echo -e "${RED}❌ 错误: 请在项目根目录运行此脚本${NC}"
    exit 1
fi

# 步骤 1: 清理
echo -e "${YELLOW}🧹 步骤 1/5: 清理之前的构建...${NC}"
flutter clean
echo -e "${GREEN}✅ 清理完成${NC}"
echo ""

# 步骤 2: 构建应用
echo -e "${YELLOW}🔨 步骤 2/5: 构建 macOS Release 版本...${NC}"
flutter build macos --release

if [ $? -ne 0 ]; then
    echo -e "${RED}❌ 构建失败${NC}"
    exit 1
fi

echo -e "${GREEN}✅ 构建完成${NC}"
echo ""

# 步骤 3: 验证应用
echo -e "${YELLOW}🔍 步骤 3/5: 验证应用文件...${NC}"
APP_PATH="${BUILD_DIR}/${APP_NAME}.app"

if [ ! -d "$APP_PATH" ]; then
    echo -e "${RED}❌ 错误: 找不到应用文件${NC}"
    echo -e "   期望位置: $APP_PATH"
    exit 1
fi

echo -e "${GREEN}✅ 应用文件验证成功${NC}"
echo ""

# 步骤 4: 创建 DMG
echo -e "${YELLOW}📦 步骤 4/5: 创建 DMG 安装包...${NC}"

# 清理旧文件
rm -rf "$TMP_DIR"
rm -f "$DMG_NAME"

# 创建临时目录
mkdir -p "$TMP_DIR"

# 复制应用
echo "   复制应用文件..."
cp -r "$APP_PATH" "$TMP_DIR/"

# 创建 Applications 链接
echo "   创建 Applications 链接..."
ln -s /Applications "$TMP_DIR/Applications"

# 检查是否安装了 create-dmg
if command -v create-dmg &> /dev/null; then
    echo "   使用 create-dmg 工具..."
    
    create-dmg \
        --volname "$APP_NAME" \
        --volicon "assets/icon/app_icon.png" \
        --window-pos 200 120 \
        --window-size 800 400 \
        --icon-size 100 \
        --icon "${APP_NAME}.app" 200 190 \
        --hide-extension "${APP_NAME}.app" \
        --app-drop-link 600 185 \
        --no-internet-enable \
        "$DMG_NAME" \
        "$TMP_DIR/" 2>/dev/null || true
    
    # create-dmg 有时会返回非零退出码但实际成功了
    if [ ! -f "$DMG_NAME" ]; then
        echo -e "${YELLOW}   create-dmg 失败，尝试使用 hdiutil...${NC}"
        hdiutil create -volname "$APP_NAME" \
            -srcfolder "$TMP_DIR" \
            -ov -format UDZO \
            "$DMG_NAME"
    fi
else
    echo "   使用 hdiutil 工具..."
    echo -e "${YELLOW}   提示: 安装 create-dmg 可获得更好的 DMG 外观${NC}"
    echo -e "   ${BLUE}brew install create-dmg${NC}"
    echo ""
    
    hdiutil create -volname "$APP_NAME" \
        -srcfolder "$TMP_DIR" \
        -ov -format UDZO \
        "$DMG_NAME"
fi

# 清理临时目录
rm -rf "$TMP_DIR"

echo -e "${GREEN}✅ DMG 创建成功${NC}"
echo ""

# 步骤 5: 显示结果
echo -e "${YELLOW}📊 步骤 5/5: 生成报告...${NC}"

if [ -f "$DMG_NAME" ]; then
    FILE_SIZE=$(du -h "$DMG_NAME" | cut -f1)
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${GREEN}✅ 打包完成！${NC}"
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
    echo -e "📦 ${BLUE}文件名称:${NC} $DMG_NAME"
    echo -e "📏 ${BLUE}文件大小:${NC} $FILE_SIZE"
    echo -e "📍 ${BLUE}文件位置:${NC} $(pwd)/$DMG_NAME"
    echo ""
    echo -e "${YELLOW}🚀 下一步操作:${NC}"
    echo "   1. 双击 DMG 文件测试安装"
    echo "   2. 拖动应用到 Applications 文件夹"
    echo "   3. 从启动台运行应用测试"
    echo ""
    echo -e "${YELLOW}💡 提示:${NC}"
    echo "   - 首次打开可能需要右键点击 → 打开"
    echo "   - 未签名的应用可能显示安全警告"
    echo "   - 运行以下命令移除隔离属性:"
    echo -e "     ${BLUE}xattr -cr /Applications/${APP_NAME}.app${NC}"
    echo ""
    
    # 询问是否打开文件夹
    read -p "是否打开文件夹查看 DMG? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        open .
    fi
else
    echo -e "${RED}❌ DMG 创建失败${NC}"
    exit 1
fi

