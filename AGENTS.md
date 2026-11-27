# AGENTS.md

Gói Cloudron cho **Rill** (rilldata), thuộc dự án kho dữ liệu CHIP.VN (repo private `mydalat/data`, luật chung ở
`/workspace/data/AGENTS.md`). Đọc trước khi sửa.

## Gói này là gì

- Binary Rill chính thức, **không sửa**, chép từ `rilldata/rill` ghim digest vào `cloudron/base` ghim digest (`Dockerfile`).
- `start.sh` đặt `HOME` và project trong `/app/data` (chỗ ghi được duy nhất), tắt analytics, `chown` mỗi lần khởi động, lần đầu tạo
  project DuckDB rỗng, rồi `exec gosu cloudron:cloudron rill start …`.
- Đăng nhập: Rill không có tài khoản; addon `proxyAuth` của Cloudron chặn trước toàn bộ app. `basicAuth: true` cho client API/MCP.
  **Không bật `supportsBearerAuth`**: Rill không kiểm token, bật lên là ai gửi Bearer bất kỳ cũng vào.

## Luật

1. Ghim mọi thứ bằng digest hoặc phiên bản chính xác. Nâng Rill: đổi `RILL_VERSION`, digest image, `upstreamVersion`, thêm mục
   `CHANGELOG`, nâng `version` của gói.
2. `CMD`, không `ENTRYPOINT` (giữ chế độ debug của Cloudron).
3. Trạng thái chỉ ở `/app/data`; không ghi đè `env.sh` của người vận hành sau lần đầu.
4. Không secret, không dữ liệu khách, không tên máy nội bộ trong repo này (repo public).
5. Git: danh tính repo-local `Lam <lamnguyen@chip.vn>`, conventional commits, không dòng attribution AI; commit + push từng bước.

## Phát hành

1. Push `main`: CI build, chạy `test/smoke.sh` (root chỉ đọc, tmpfs, volume), đẩy `ghcr.io/mydalat/cloudron-rill:<version>` và
   `:<version>-<sha>`, in digest ở Summary.
2. Gói image trên GHCR phải ở chế độ **public** để Cloudron kéo được.
3. `CloudronVersions.json` tạo bằng CLI `cloudron` (`cloudron versions add --image ghcr.io/mydalat/cloudron-rill@sha256:…`), không viết
   tay. Thêm một bản mới vào file là mọi bản cài tự nhận cập nhật nếu bật tự cập nhật: thử bằng `--state testing` trước.
4. Cài: dashboard Cloudron → Install Community App → URL raw của `CloudronVersions.json`.
