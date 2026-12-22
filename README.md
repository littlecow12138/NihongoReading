# 日语短文练习

个人用的日语短文练习：后端部署在阿里云轻量服务器，iPhone 上用 SwiftUI App 做短文翻译、批改、笔记、每日生词复习和阶段测验。

## 后端

```bash
cd server
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
cp .env.example .env
# 填入 APP_TOKEN 和 DASHSCOPE_API_KEY；本地无密钥时可设 MOCK_LLM=true
.venv/bin/uvicorn app.main:app --reload --port 8000
```

测试：

```bash
cd server
.venv/bin/pytest -q
```

未配置 `DASHSCOPE_API_KEY` 时，服务会使用内置示例短文和批改，便于先把流程跑通。

## iOS

1. 用 Xcode 打开 `ios/NihongoReading.xcodeproj`。
2. 修改 `ios/NihongoReading/AppConfig.swift` 里的服务器地址和访问令牌，与服务器 `.env` 中的 `APP_TOKEN` 一致。
3. 选自己的开发团队，安装到 iPhone。

设置页只保留「标注日文读音」。模型密钥只放在服务器。

## 部署到阿里云轻量服务器

防火墙只开 22、80、443。把仓库放到服务器后执行：

```bash
bash server/deploy/install.sh
```

然后编辑 `/opt/nihongo/server/.env`，写入 `APP_TOKEN` 和 `DASHSCOPE_API_KEY`，再执行 `sudo systemctl restart nihongo`。有域名后再配 HTTPS 证书。

本仓库可以在 Linux 上跑通后端；iOS 工程需要在 Mac 和 Xcode 上编译安装。装到手机前，把 `AppConfig.swift` 里的地址改成服务器 HTTPS 地址。
