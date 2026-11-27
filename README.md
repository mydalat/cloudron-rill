# Rill cho Cloudron

Gói [Cloudron](https://cloudron.io) cho [Rill](https://www.rilldata.com) (Apache-2.0), chạy bản Rill Developer chính thức không sửa,
sau màn đăng nhập của Cloudron. Gói không chính thức, không liên kết với Rill Data, Inc.

- Rill **0.92.1**, nền `cloudron/base:6.0.1`.
- Cài: dashboard Cloudron → *Install Community App* → dán URL raw của `CloudronVersions.json` trong repo này.
- Cài đặt ở `/app/data/env.sh` (`RILL_PREVIEW=true` cho chế độ chỉ xem). Không cấu hình git thì project nằm ở `/app/data/project`.
- Project từ git: đặt `RILL_GIT_URL`, `RILL_GIT_BRANCH`, `RILL_GIT_SUBDIR` trong `env.sh`; app tự sinh deploy key (in ra log và ở
  `/app/data/.ssh/deploy_key.pub`), thêm key đó vào repo dạng chỉ đọc. App kéo repo khi khởi động và mỗi 5 phút (addon `scheduler`).
- Mật khẩu connector để ở `/app/data/rill.env` (được chép thành `.env` của project), không bao giờ vào git.
- MCP: `https://<tên miền app>/mcp`, xác thực HTTP Basic bằng một tài khoản Cloudron (nên dùng tài khoản riêng cho máy).

Thử ở máy: `docker build -t local/cloudron-rill . && test/smoke.sh local/cloudron-rill`.
