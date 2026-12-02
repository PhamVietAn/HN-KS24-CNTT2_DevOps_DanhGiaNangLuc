# Bài làm DevOps – ShopLite

Họ tên:
Mã sinh viên:
Lớp: HN-KS24-CNTT2
Repository: https://github.com/PhamVietAn/HN-KS24-CNTT2_DevOps_DanhGiaNangLuc

> Ghi chú: bài luyện tập, làm trên máy cá nhân (Windows + Docker Desktop) thay cho Codespaces vì Codespace bị lag.

## Pha 1 (không dùng AI) – tự đánh dấu phần đã push trước mốc 1

- [x] 4.1.1 Git  - [x] 4.1.2 Nginx  - [x] 4.1.3 PostgreSQL
- [x] 4.2.1 Dockerfile  - [x] 4.2.2 docker-compose  - [x] 4.2.3 CI

Tóm tắt:
- 4.1.1: `git merge feature/tim-kiem` (merge commit), sửa xung đột CHANGELOG.md giữ cả 2 dòng; `git revert bb4cd17`; `git rm --cached .env.local` + `.gitignore` thêm `.env*` / `**/.env*` và ngoại lệ `!.env.example` / `!**/.env.example`; tag có chú thích `v1.0.1`.
- 4.1.2 / 4.1.3: trước khi `docker run`, script `docker stop` + `docker rm -f` container cùng tên nên chạy lại được nhiều lần (volume `pgdata-tk` giữ nguyên).
- 4.2.1: build bằng `gradle:8.10.2-jdk17-alpine`, chạy bằng `eclipse-temurin:17-jre-alpine` (~247 MB), user `shop`, HEALTHCHECK bằng `wget`.
- 4.2.2: compose có 2 dịch vụ `database` và `shop`, ánh xạ khoá trong .env (DB_NAME, DB_USER, DB_PASSWORD, APP_PORT, APP_VERSION) sang biến môi trường của app, có volume `shop-db-data` và network `shop-net`, `restart: on-failure`.
- 4.2.3: `.github/workflows/ci.yml` gồm checkout, setup-java 17, setup-gradle (cache), test, bootJar, upload-artifact `app-jar`.

## Pha 2 (được dùng AI)

### Báo cáo sự cố hệ thống junior/

| # | Hiện tượng (lỗi gì, xem ở đâu) | Nguyên nhân | Cách sửa | Kiểm chứng bằng lệnh nào |
|---|---|---|---|---|
| 1 | `docker compose up` dừng ngay: `service "web" depends on undefined service "api": invalid compose project` | `web.depends_on` trỏ tới dịch vụ `api`, nhưng không có dịch vụ nào tên như vậy (tên đúng là `shop`) | Đổi thành `depends_on: shop` (kèm `condition: service_healthy`) | `docker compose -f junior/docker-compose.yml config` |
| 2 | Container web không chạy được: mount lỗi "not a directory" / nginx không đọc được cấu hình | Mount cả thư mục `./nginx` vào đường dẫn **tệp** `/etc/nginx/conf.d/default.conf` | Mount đúng tệp: `./nginx/default.conf:/etc/nginx/conf.d/default.conf:ro` | `docker compose ... ps`, `docker compose ... logs web` |
| 3 | Gọi qua proxy cổng 8085 bị 502 Bad Gateway | `default.conf` proxy tới `shop:8080`, nhưng shop chạy cổng 9090 (`SERVER_PORT`, không được đổi) | `proxy_pass http://shop:9090;` | `curl -i http://localhost:8085/api/products` → 200 |
| 4 | shop không kết nối được CSDL: `FATAL: database "shoplite" does not exist` (xem `docker compose logs shop`) | db tạo CSDL `POSTGRES_DB: shop` còn app dùng `DB_NAME: shoplite` | Thống nhất `POSTGRES_DB: shoplite` | `curl http://localhost:8085/actuator/health` → db UP |
| 5 | Lần đầu chạy trên volume trống, shop khởi động lỗi rồi phải chạy lại; chưa có trạng thái healthy | `depends_on` chỉ chờ container db **khởi động**, chưa chờ Postgres sẵn sàng; không có healthcheck | Thêm healthcheck `pg_isready` cho db, healthcheck `wget /actuator/health` cổng 9090 cho shop; shop `depends_on db: service_healthy`, web chờ shop healthy | `docker compose ... down -v && up -d`, `docker compose ... ps` (healthy), `docker inspect -f '{{.RestartCount}}' shoplite-tk-shop-1` → 0 |
| 6 | (Nâng cao) Thiếu chính sách khởi động lại và giới hạn bộ nhớ | – | Mọi dịch vụ `restart: unless-stopped`; shop `mem_limit: 512m`; chỉ web mở cổng 8085 | `docker inspect shoplite-tk-shop-1` |

### Pipeline phát hành (release.yml): lỗi đã sửa

| # | Lỗi | Cách sửa |
|---|---|---|
| 1 | Chạy khi có sự kiện `release: published`, không chạy khi push tag `phat-hanh-*` | `on: push: tags: ['phat-hanh-*']` |
| 2 | `setup-java` thiếu `distribution` (bắt buộc), nên step báo lỗi | `distribution: temurin` |
| 3 | `run: gradlew test` → `gradlew: command not found` (không có `./`, có thể thiếu quyền chạy) | `chmod +x gradlew && ./gradlew test` |
| 4 | `permissions` chỉ có `contents: read`, nên GITHUB_TOKEN không đẩy được lên GHCR | Thêm `packages: write` |
| 5 | `push: false`, nên image không được đẩy lên | `push: true` |
| 6 | Tên image dùng `github.repository_owner` = `PhamVietAn` có chữ hoa, GHCR báo `repository name must be lowercase` | Thêm step đổi sang chữ thường: `${GITHUB_REPOSITORY_OWNER,,}` |
| 7 | (Nâng cao) Đẩy image kể cả khi test đỏ; không có tag latest; /api/version không đúng tên tag | Tách job `test`, job `image` có `needs: test`; thêm tag `latest`; `build-args: APP_VERSION=${{ github.ref_name }}` (Dockerfile có `ARG APP_VERSION` → `ENV`) |

Kiểm chứng: tab Actions xanh trên tag `phat-hanh-1`; `docker run -e SPRING_PROFILES_ACTIVE=local -p 8080:8080 ghcr.io/phamvietan/shoplite-shop:phat-hanh-1` rồi `curl localhost:8080/api/version` → `{"version":"phat-hanh-1"}`.

### Nhật ký dùng AI

| # | Bạn hỏi AI điều gì | AI gợi ý gì | Bạn giữ / sửa / bỏ, vì sao |
|---|---|---|---|
| 1 | Nhờ AI (Claude Code) làm toàn bộ bài luyện tập trên máy cá nhân | Các lệnh Git, script, Dockerfile, compose, CI như phần trên | Giữ. Đã tự chạy kiểm chứng từng phần: script chạy 2 lần, image ~247 MB, healthy, compose với .env khác mẫu, down/up còn dữ liệu, CI xanh |
| 2 | Script `run_db.sh` chạy lần 2 ngay sau lần 1 làm Postgres hỏng volume (`could not open file "global/pg_filenode.map"`) | `docker rm -f` kill (SIGKILL) container lúc đang initdb; nên `docker stop` (dừng êm) trước khi `rm` | Giữ. Đã xoá volume test, chạy lại: ổn định |
| 3 | Dockerfile dùng `./gradlew` trong container | Trên Windows (autocrlf) gradlew có thể bị CRLF, gây lỗi `/bin/sh^M`; nên dùng lệnh `gradle` có sẵn trong image build, thêm `.gitattributes` giữ LF cho `*.sh`, `gradlew` | Giữ. Build bằng `gradle bootJar`, không phụ thuộc kiểu xuống dòng |
| 4 | Gợi ý `RUN chown` sau `COPY` jar | Làm jar bị nhân đôi trong một layer (+53 MB) | Sửa thành `COPY --chown=shop:shop` |
| 5 | Mount `$(pwd)/intern/site` khi chạy bằng Git Bash bị đổi đường dẫn sai | Do Git Bash tự đổi đường dẫn (MSYS path conversion), Linux không bị | Giữ script chuẩn POSIX cho bộ chấm Linux; khi test trên Windows thì đặt `MSYS_NO_PATHCONV=1` |
