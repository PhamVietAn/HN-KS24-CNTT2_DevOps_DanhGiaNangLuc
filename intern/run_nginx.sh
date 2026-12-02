#!/bin/sh
# Mục 4.1.2 – chạy trang tĩnh bằng image nginx có sẵn. Viết lệnh bên dưới.
# Script phải chạy được nhiều lần liên tiếp mà không lỗi.
cd "$(dirname "$0")/.." || exit 1

# Xoá container cũ cùng tên (nếu có) để chạy lại không lỗi
docker rm -f web-static >/dev/null 2>&1 || true

docker run -d \
  --name web-static \
  --restart on-failure:3 \
  -p 8084:80 \
  -v "$(pwd)/intern/site:/usr/share/nginx/html:ro" \
  nginx:1.27-alpine
