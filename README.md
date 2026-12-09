# DACN — RiskMind

Website thương mại điện tử hỗ trợ mua sắm, quản lý cửa hàng, chương trình khách hàng thân thiết và đánh giá rủi ro từ lịch sử giao dịch. Dự án gồm Website React, Backend NestJS, ứng dụng Flutter và dịch vụ học máy FastAPI dùng chung PostgreSQL.

## Chức năng

| Vai trò | Chức năng chính |
| --- | --- |
| Khách hàng | Đăng ký, đăng nhập, tìm sản phẩm, xem cửa hàng, giỏ hàng, đặt hàng, theo dõi đơn, quản lý địa chỉ, yêu thích và thông báo. |
| Khách hàng thân thiết | Xem điểm và hạng thành viên, lịch sử điểm, đổi phần thưởng, sử dụng phiếu ưu đãi, gửi và theo dõi khiếu nại. |
| Người bán | Quản lý sản phẩm, tồn kho và đơn hàng thuộc cửa hàng được cấp quyền; xem thống kê, đánh giá rủi ro đơn hàng và ghi nhận quyết định xử lý. |
| Quản trị viên | Quản lý tài khoản, cửa hàng, danh mục, sản phẩm, đơn hàng, mã giảm giá, chính sách tích điểm, phần thưởng, khiếu nại, điều chỉnh điểm và nhật ký. |

Đăng ký công khai tạo tài khoản khách hàng. Các chức năng người bán và quản trị yêu cầu tài khoản được cấp vai trò tương ứng. Người bán chỉ truy cập được dữ liệu cửa hàng thuộc phạm vi được cấp quyền.

## Công nghệ

| Thành phần | Công nghệ |
| --- | --- |
| Website | React 19, Vite, JavaScript/JSX, React Router, Bootstrap |
| Backend | NestJS, TypeScript, Prisma ORM 7, REST API |
| Xác thực | JWT và phân quyền theo vai trò |
| Cơ sở dữ liệu | PostgreSQL 17 |
| Mobile | Flutter, Dart |
| Học máy | Python, FastAPI, scikit-learn; CatBoost tùy chọn |
| Dịch vụ bổ sung | Redis, Resend, MoMo/VNPay khi có cấu hình phù hợp |

## Cấu trúc thư mục

```text
DACN/
├── backend/
│   ├── src/                       # API, xác thực và nghiệp vụ
│   ├── prisma/                    # Schema, migration PostgreSQL, chính sách mặc định
│   ├── scripts/                   # Triển khai database và công cụ vận hành
│   ├── public/products/           # Tài nguyên ảnh sản phẩm
│   └── .env.example               # Cấu hình Backend mẫu
├── frontend/
│   ├── web/                       # Website khách hàng, người bán và quản trị
│   └── mobile/                    # Ứng dụng Flutter
├── ml/                            # Tổng hợp đặc trưng và công cụ chuẩn bị dữ liệu
├── ml-service/                    # Huấn luyện và API học máy
├── IMAGE/                         # Tài nguyên thiết kế tham khảo
├── create-all-postgresql.sql      # Schema và cấu hình ban đầu cho database rỗng
├── compose.loyalty.yml            # PostgreSQL, Redis, Backend và Website qua Docker
├── .env.docker.example
├── Dockerfile
└── README.md
```

## Cài đặt trên máy cá nhân

Các lệnh dưới đây dùng PowerShell và được chạy từ thư mục gốc `DACN`, trừ khi có ghi khác. Mỗi dịch vụ cần một terminal riêng.

### 1. Yêu cầu

- Node.js 24 và npm.
- PostgreSQL 17 đang hoạt động; pgAdmin 4 dùng để quản lý database.
- Python và môi trường ảo nếu chạy phần học máy.
- Flutter SDK phù hợp với `frontend/mobile/pubspec.yaml` nếu chạy mobile.

Không cần cài dependency npm ở thư mục gốc. Các thư mục `backend` và `frontend/web` có `package.json` riêng.

### 2. Tạo database PostgreSQL

Trong pgAdmin, kết nối đến PostgreSQL bằng tài khoản có quyền tạo role/database. Chạy từng lệnh sau, thay `YOUR_PASSWORD` bằng mật khẩu do bạn chọn:

```sql
CREATE ROLE dacn_user LOGIN PASSWORD 'YOUR_PASSWORD';
CREATE DATABASE dacn OWNER dacn_user;
```

Nếu role hoặc database đã tồn tại, sử dụng thông tin hiện có thay vì tạo lại. pgAdmin là công cụ quản lý; đóng pgAdmin không đồng nghĩa đã dừng máy chủ PostgreSQL.

### 3. Cấu hình và chạy Backend

```powershell
cd backend
npm ci
if (!(Test-Path .env)) { Copy-Item .env.example .env }
```

Mở `backend/.env`, điền kết nối đúng với database vừa tạo:

```dotenv
DATABASE_URL=postgresql://dacn_user:YOUR_PASSWORD@127.0.0.1:5432/dacn
JWT_SECRET=YOUR_GENERATED_SECRET
CORS_ORIGINS=http://localhost:5173,http://127.0.0.1:5173
```

Dùng lệnh sau để tạo một giá trị ngẫu nhiên cho `JWT_SECRET`, rồi chép kết quả vào `.env`:

```powershell
node -e "console.log(require('crypto').randomBytes(48).toString('hex'))"
```

Mật khẩu có ký tự đặc biệt phải được URL-encode khi đưa vào `DATABASE_URL`. Cổng `5432` là ví dụ; thay bằng cổng PostgreSQL đang sử dụng trên máy của bạn.

Trong terminal Backend, chạy:

```powershell
npx prisma generate
npm run db:deploy
npm run start:dev
```

- Backend mặc định: `http://localhost:3000`.
- Kiểm tra kết nối: mở `http://localhost:3000/health`.
- `db:deploy` tạo cấu trúc bảng và chính sách mặc định bằng migration.
- Backend kiểm tra kết nối PostgreSQL trước khi khởi động.

**Chọn một cách khởi tạo database:** ưu tiên migration bằng `npm run db:deploy`. File [create-all-postgresql.sql](create-all-postgresql.sql) là phương án SQL thủ công cho database rỗng. Không chạy cả hai cách liên tiếp trên cùng database nếu chưa thực hiện baseline migration. Các tài liệu/script SQL Server cũ chỉ là nguồn tham khảo; runtime hiện tại dùng PostgreSQL.

### 4. Chạy Website

Mở terminal mới tại thư mục gốc:

```powershell
cd frontend/web
npm ci
if (!(Test-Path .env)) { Copy-Item .env.example .env }
npm run dev
```

Cấu hình mặc định trong `frontend/web/.env`:

```dotenv
VITE_API_BASE_URL=/api
```

Website mặc định: `http://localhost:5173`. Vite chuyển tiếp `/api` đến Backend tại `http://127.0.0.1:3000`. Nếu Vite chọn cổng khác vì cổng 5173 đang được sử dụng, mở địa chỉ được in trong terminal.

### 5. Tài khoản và dữ liệu ban đầu

Repository không chứa tài khoản, mật khẩu hay bản sao database trên máy phát triển. Sau migration, database chỉ có cấu trúc và cấu hình tối thiểu; danh sách sản phẩm/đơn hàng có thể trống.

- Khách hàng: đăng ký trực tiếp trên Website.
- Quản trị viên local: chạy lệnh sau trong thư mục `backend`:

```powershell
npm run loyalty:admins -- --demo
```

Lệnh tạo tài khoản quản trị local với mật khẩu ngẫu nhiên. Xem thông tin trong `backend/.local/loyalty-admins.json`; file này được Git bỏ qua. Lệnh không ghi đè tài khoản đang có.

Đăng nhập quản trị để quản lý tài khoản, cửa hàng và sản phẩm. Tài khoản người bán cần được gắn với cửa hàng có dữ liệu trước khi kiểm thử quản lý đơn hoặc chấm điểm.

### 6. Mobile — tùy chọn

Mở terminal mới tại thư mục gốc:

```powershell
cd frontend/mobile
flutter pub get
```

Windows:

```powershell
flutter run -d windows --dart-define=API_BASE_URL=http://127.0.0.1:3000
```

Android Emulator:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

Với điện thoại thật, dùng địa chỉ LAN của máy chạy Backend và bảo đảm hai thiết bị kết nối được với nhau. Nếu vừa đổi tên/di chuyển thư mục và gặp lỗi CMake cache, chạy `flutter clean`, `flutter pub get` rồi build lại.

## Đánh giá rủi ro

### Chấm điểm theo lịch sử — đang được sử dụng khi chưa có ML phù hợp

Quy tắc `risk_heuristic`, phiên bản `3.0.0`:

```text
Điểm = 100 × số đơn có kết quả bất lợi / số đơn đã có kết quả
```

- Kết quả bất lợi: `CANCELLED`, `RETURNED`, `FAILED`, `NON_RECEIVED`.
- Đơn đã có kết quả gồm các trạng thái trên cùng `COMPLETED`, `DELIVERED`.
- Đơn đang xử lý không được dùng để làm giảm tỷ lệ.
- Đánh giá một đơn sẽ loại chính đơn đó khỏi lịch sử đầu vào.
- Ít hơn 5 đơn có kết quả: trả thông báo chưa đủ cơ sở đánh giá.
- Đặc trưng được tính theo lịch sử trạng thái trước thời điểm đánh giá.
- Giao diện hiển thị nguồn, phiên bản, số đơn làm căn cứ và khoảng Wilson 95%.

Ngưỡng phân loại 25/50/80 là chính sách thử nghiệm. Điểm lịch sử không phải xác suất gian lận; hủy, trả hàng hoặc giao thất bại cũng không mặc định là lỗi của người mua. Hệ thống cung cấp thông tin để người bán rà soát, không tự hủy đơn hoặc khóa tài khoản do điểm số.

Kiểm thử trên Website:

1. Đăng nhập người bán có cửa hàng và đơn hàng.
2. Mở **Đơn hàng → Chi tiết → Đánh giá đơn hàng/Đánh giá lại**.
3. Kiểm tra điểm, nguồn đánh giá và lịch sử làm căn cứ.
4. Quản trị có thể tìm và đánh giá đơn trong **Rủi ro giao dịch**.

### Dịch vụ học máy — tùy chọn

Backend vẫn dùng được nhánh quy tắc khi dịch vụ ML không có mô hình phù hợp.

Từ thư mục gốc:

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r ml-service/requirements.txt
cd ml-service
uvicorn app:app --host 127.0.0.1 --port 8000
```

Thiết lập `ML_SERVICE_URL=http://127.0.0.1:8000` và `ML_SERVICE_TOKEN` ngẫu nhiên, ít nhất 32 ký tự trong `backend/.env`. Dịch vụ Python đọc cùng cấu hình; khởi động lại dịch vụ sau khi thay đổi biến môi trường.

Trong thư mục `ml-service`, so sánh mô hình mà không công bố:

```powershell
python train.py --dry-run
```

Thử thêm CatBoost:

```powershell
pip install -r requirements-catboost.txt
python train.py --catboost --dry-run
```

Quy trình cần dữ liệu lịch sử và snapshot đặc trưng đã được tạo. Database mới chưa có dữ liệu sẽ không đủ điều kiện huấn luyện. Khi chạy `python train.py` không có `--dry-run`, quy trình chỉ công bố ứng viên nếu vượt các điều kiện đánh giá đã định trước.

**Tình trạng nghiên cứu:** các thử nghiệm mở rộng sử dụng dữ liệu mô phỏng, gồm Logistic Regression, Random Forest, Gradient Boosting và CatBoost. Mục tiêu Accuracy 90% chưa đạt; chưa có cơ sở xác nhận hiệu quả trên giao dịch thực tế. Bộ dữ liệu, báo cáo thử nghiệm và artifact local không nằm trong repository này. Các mô hình thử nghiệm không tự được kích hoạt trên Website.

Các script chuẩn bị và thử nghiệm:

- [generate_training_sandbox.py](ml/scripts/generate_training_sandbox.py): tạo database mô phỏng riêng, tính 9 đặc trưng và thử Logistic Regression.
- [benchmark_non_receipt_features.py](ml/scripts/benchmark_non_receipt_features.py): thử 26 đặc trưng lịch sử và so sánh mô hình trên nhóm người mua độc lập.

Hai script nghiên cứu này cần thêm Psycopg 3, file CSV nguồn được cung cấp riêng và danh mục sản phẩm đang hoạt động trong database. Script tạo sandbox còn yêu cầu tài khoản PostgreSQL có quyền tạo database. Chỉ chạy khi đã chuẩn bị các điều kiện đó:

```powershell
pip install "psycopg[binary]>=3.2,<4"
```

`benchmark_non_receipt_features.py` phát lại chính xác bộ dữ liệu 20.000 người mua với seed `20261211`, ngày chốt `2026-12-09`; cần bộ CSV chia tập tương ứng trong `.local/non-receive-accuracy20k-20261209` hoặc truyền `--existing` đến đúng thư mục. Đây là công cụ nghiên cứu có điều kiện đầu vào, không phải bước bắt buộc để chạy Website.

Nhãn của hai thử nghiệm trên là **người mua phát sinh sự kiện không nhận hàng trong 14 ngày tiếp theo**, khác với kết luận một đơn cụ thể sẽ bị từ chối nhận. Chúng không thay thế trực tiếp mô hình của nhánh phục vụ hiện có.

## Đường dẫn chính

| Khu vực | Đường dẫn |
| --- | --- |
| Trang chủ | `/` |
| Đăng nhập / Đăng ký | `/dang-nhap`, `/dang-ky` |
| Quên mật khẩu | `/quen-mat-khau` |
| Sản phẩm / Cửa hàng | `/san-pham`, `/cua-hang` |
| Mã giảm giá | `/ma-giam-gia` |
| Giỏ hàng / Thanh toán | `/gio-hang`, `/thanh-toan` |
| Đơn hàng của khách | `/don-hang` |
| Khách hàng thân thiết | `/khach-hang-than-thiet` |
| Kênh người bán | `/nguoi-ban` |
| Đơn hàng của người bán | `/nguoi-ban/don-hang` |
| Quản trị | `/quan-tri` |
| Quản trị khách hàng thân thiết | `/quan-tri/khach-hang-than-thiet` |
| Rủi ro giao dịch | `/quan-tri/rui-ro` |

Route và quyền truy cập được khai báo trong [App.jsx](frontend/web/src/App.jsx).

## Dịch vụ bổ sung

- **Redis:** cấu hình `REDIS_URL` để bật cache; có thể để trống khi chạy local.
- **Email:** chế độ `MAIL_TRANSPORT=file` lưu thư khôi phục trong `backend/.local/mail-outbox`. Muốn gửi email thật cần cấu hình Resend và địa chỉ gửi hợp lệ.
- **MoMo/VNPay:** cần tài khoản sandbox/merchant, khóa và callback phù hợp. Nếu chưa cấu hình, sử dụng phương thức thanh toán được môi trường hiện tại hỗ trợ.
- **Khách hàng thân thiết:** tác vụ đối soát điểm chạy trong Backend; dữ liệu có thể cập nhật sau một chu kỳ xử lý. Đổi thưởng, điều chỉnh và thu hồi điểm có kiểm tra điều kiện và ghi nhật ký.

## Docker — tùy chọn

Cài Docker và Docker Compose, sau đó từ thư mục gốc:

```powershell
if (!(Test-Path .env.docker)) { Copy-Item .env.docker.example .env.docker }
```

Điền `POSTGRES_PASSWORD` và `JWT_SECRET` trong `.env.docker`. Nên tạo mật khẩu PostgreSQL dạng hex vì mật khẩu được đưa vào URL kết nối. Tiếp theo:

```powershell
docker compose --env-file .env.docker -f compose.loyalty.yml up --build -d
```

Compose khởi chạy PostgreSQL, Redis, migration, Backend và Website. Cổng mặc định: Website `5173`, API `3000`, PostgreSQL trên máy host `5433`. Nếu dịch vụ local đang dùng các cổng này, cấu hình cổng khác trong `.env.docker`.

## Kiểm tra và build

Trong `backend`:

```powershell
npm run lint
npm run typecheck
npm run build
npm run start:prod
```

Trong `frontend/web`:

```powershell
npm run lint
npm run build
```

Trong `frontend/mobile`, sau `flutter pub get`:

```powershell
dart analyze lib
flutter build bundle --no-pub
```

Đây là các lệnh kiểm tra để chạy trên môi trường của bạn; danh sách lệnh không thay thế kết quả kiểm thử của một bản triển khai cụ thể.

## Một số lỗi thường gặp

| Hiện tượng | Kiểm tra |
| --- | --- |
| Vite báo `ECONNREFUSED 127.0.0.1:3000` | Backend chưa chạy hoặc khởi động lỗi. Xem terminal Backend trước. |
| Backend không kết nối PostgreSQL | Kiểm tra dịch vụ PostgreSQL, cổng, database, tài khoản và `DATABASE_URL`. |
| Prisma báo thiếu bảng/cột | Kiểm tra đã áp dụng migration vào đúng database chưa. |
| Trang quản lý trống sau khi cài mới | Migration không kèm dữ liệu giao dịch trên máy phát triển; cần tạo tài khoản, cửa hàng, sản phẩm và đơn thử. |
| Người bán không thấy đơn | Kiểm tra tài khoản đã được gắn với cửa hàng có đơn hàng hay chưa. |
| Không có kết quả ML | Kiểm tra dịch vụ, token và mô hình được công bố; xem nguồn đánh giá quy tắc trên giao diện. |
| Thư khôi phục không đến email | Kiểm tra đang dùng chế độ lưu thư local hay dịch vụ gửi thật. |

## Phạm vi mã nguồn công khai

Repository chứa mã nguồn, migration PostgreSQL, cấu hình mẫu và tài nguyên ứng dụng. `.gitignore` loại thông tin cấu hình thật, mật khẩu, khóa, dependency đã cài, thư mục build, dữ liệu riêng và artifact huấn luyện local.

Người tải repository cần tự cấu hình `.env` và khởi tạo database. Các tài khoản hoặc đơn mẫu trên máy phát triển không tự xuất hiện trong bản cài mới.
