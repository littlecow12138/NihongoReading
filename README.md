# 日语短文练习

个人用的日语练习。短文、翻译和批改在 Cursor 里完成；服务器只保存整理好的笔记和复习进度；iPhone App 负责今日复习、词库和阶段测验。

## 后端

```bash
cd server
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
cp .env.example .env
.venv/bin/uvicorn app.main:app --reload --port 8000
```

测试：

```bash
cd server
.venv/bin/pytest -q
```

Cursor 批改后，把本轮笔记同步到服务器：

```bash
NIHONGO_APP_TOKEN=你的APP_TOKEN python3 server/scripts/sync_notes.py notes.json
```

`notes.json` 格式：

```json
{
  "source": "第9组 · 车站",
  "mark_miss": true,
  "notes": [
    {"kind": "word", "jp": "切符", "reading": "きっぷ", "meaning": "车票", "example": "切符を一枚ください。"}
  ]
}
```

## iOS

1. 用 Xcode 打开 `ios/NihongoReading.xcodeproj`。
2. `ios/NihongoReading/AppConfig.swift` 已写入服务器地址和访问令牌。
3. 选自己的开发团队，安装到 iPhone。
4. 上传 App Store Connect 前，确认 `Assets.xcassets` 里的 `AppIcon` 已显示 1024 图标，然后重新 Archive。当前构建号是 `3`。请使用分支 `cursor/deploy-nihongo-backend-8492`，不要用 `main` 或旧的 `cursor/nihongo-ios-app-46c3`。

App 只有今日、笔记、测验。设置页只保留「标注日文读音」。

## 部署

这台机器上已经跑着其他网站。把后端放到 `/opt/nihongo`，Nginx 只增加 `/v1/` 反向代理。

健康检查：`curl -s https://sunjingshuang.tech/v1/health`
