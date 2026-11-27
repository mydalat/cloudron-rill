# Rill cho Cloudron

Gói [Cloudron](https://cloudron.io) cho [Rill](https://www.rilldata.com) (Apache-2.0), chạy bản Rill Developer chính thức không sửa,
sau màn đăng nhập của Cloudron. Gói không chính thức, không liên kết với Rill Data, Inc.

- Rill **0.92.1**, nền `cloudron/base:6.0.1`.
- Cài: dashboard Cloudron → *Install Community App* → dán URL raw của `CloudronVersions.json` trong repo này.
- Project Rill nằm ở `/app/data/project`; cài đặt ở `/app/data/env.sh` (`RILL_PREVIEW=true` cho chế độ chỉ xem).
- MCP: `https://<tên miền app>/mcp`, xác thực HTTP Basic bằng một tài khoản Cloudron (nên dùng tài khoản riêng cho máy).

Thử ở máy: `docker build -t local/cloudron-rill . && test/smoke.sh local/cloudron-rill`.
