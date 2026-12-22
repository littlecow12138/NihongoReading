# 日语短文练习

个人用的日语短文练习：后端部署在阿里云 ECS，iPhone 上用 SwiftUI App 做短文翻译、批改、笔记、每日生词复习和阶段测验。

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
2. `ios/NihongoReading/AppConfig.swift` 已写入服务器地址 `https://sunjingshuang.tech` 和访问令牌，需与服务器 `/opt/nihongo/server/.env` 中的 `APP_TOKEN` 一致。
3. 选自己的开发团队，安装到 iPhone。

设置页只保留「标注日文读音」。模型密钥只放在服务器。

## 部署到已有站点的 ECS

这台机器上已经跑着其他网站。不要用会改掉默认站点的旧安装方式。把后端放到 `/opt/nihongo`，Nginx 只增加 `/v1/` 反向代理，保留现有 `/health`、`/api/` 和管理后台。

```bash
bash server/deploy/install.sh
```

然后编辑 `/opt/nihongo/server/.env`，写入 `APP_TOKEN` 和 `DASHSCOPE_API_KEY`，再执行 `sudo systemctl restart nihongo`。把 `server/deploy/nginx-v1.location.conf` 加进现有 HTTPS/HTTP server 块后重载 Nginx。

健康检查：`curl -s https://sunjingshuang.tech/v1/health`
