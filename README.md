<div align="center">

# VocaBoost

**Hỗ trợ học từ vựng tiếng Anh**

Ứng dụng di động giúp người Việt học từ vựng tiếng Anh trình độ A1–B1, tích hợp gamification và lộ trình ôn tập được cá nhân hóa bằng thuật toán FSRS.

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore-FFCA28?logo=firebase&logoColor=black)
![Platform](https://img.shields.io/badge/Android-3DDC84?logo=android&logoColor=white)
![Material 3](https://img.shields.io/badge/Material-3-6750A4?logo=materialdesign&logoColor=white)

</div>

---

## Mục lục

1. [Giới thiệu](#1-giới-thiệu)
2. [Tính năng](#2-tính-năng)
3. [Công nghệ sử dụng](#3-công-nghệ-sử-dụng)
4. [Kiến trúc và cấu trúc thư mục](#4-kiến-trúc-và-cấu-trúc-thư-mục)
5. [Mô hình dữ liệu Firestore](#5-mô-hình-dữ-liệu-firestore)
6. [Cài đặt và chạy ứng dụng](#6-cài-đặt-và-chạy-ứng-dụng)
7. [Nạp dữ liệu mẫu](#7-nạp-dữ-liệu-mẫu)
8. [Bảng xếp hạng tuần](#8-bảng-xếp-hạng-tuần)
9. [Kiểm thử và đóng gói APK](#9-kiểm-thử-và-đóng-gói-apk)
10. [Bảo mật và dữ liệu nhạy cảm](#10-bảo-mật-và-dữ-liệu-nhạy-cảm)
11. [Hạn chế đã biết](#11-hạn-chế-đã-biết)
12. [Giấy phép](#12-giấy-phép)

---

## 1. Giới thiệu

VocaBoost là đồ án tốt nghiệp với đề tài **"Xây dựng ứng dụng học từ vựng tiếng Anh tích hợp Gamification và cá nhân hóa lộ trình ôn tập"**.

Ứng dụng giải quyết hai vấn đề thường gặp khi tự học từ vựng:

- **Học xong nhanh quên:** mỗi từ có lịch ôn riêng do thuật toán lặp lại ngắt quãng FSRS tính từ chính kết quả ôn tập của người học, nên chỉ phải ôn những từ thật sự cần ôn.
- **Khó duy trì động lực:** hệ thống XP, cấp độ, chuỗi ngày học, huy hiệu và bảng xếp hạng tuần giúp việc học đều đặn hơn.

Ứng dụng còn có chức năng **luyện phát âm** (nói vào micro và nhận điểm) và một phân hệ **quản trị** để quản lý nội dung và tài khoản.

> **Phạm vi:** ứng dụng chạy hoàn toàn trên Firebase gói miễn phí (Authentication và Cloud Firestore). Không sử dụng Firebase Storage, Cloud Functions, thanh toán hay API trí tuệ nhân tạo trả phí.

<!--
Ảnh minh họa (thêm sau): đặt ảnh chụp màn hình vào screenshots/ rồi bỏ chú thích các dòng dưới.

| Đăng nhập | Trang chủ | Ôn tập | Phát âm | Thống kê |
|---|---|---|---|---|
| ![](screenshots/login.png) | ![](screenshots/home.png) | ![](screenshots/review.png) | ![](screenshots/pronunciation.png) | ![](screenshots/stats.png) |
-->

## 2. Tính năng

### Dành cho học viên

| Nhóm | Mô tả |
|---|---|
| **Tài khoản** | Đăng ký, đăng nhập bằng email/mật khẩu hoặc tài khoản Google; màn giới thiệu 3 trang cho lần mở đầu tiên. |
| **Kho từ vựng** | 10 chủ đề, 500 từ trình độ A1–B1. Mỗi từ có phiên âm IPA, nghĩa tiếng Việt, loại từ, mức CEFR, câu ví dụ kèm bản dịch và phát âm mẫu (text-to-speech). |
| **Học từ mới** | Học theo chủ đề bằng thẻ ghi nhớ (flashcard). |
| **Ôn tập thích ứng** | Lịch ôn từng từ do FSRS tính, hàng đợi chỉ gồm các từ đến hạn. |
| **Bài kiểm tra** | Ba dạng: trắc nghiệm, điền từ vào chỗ trống, nghe và chọn từ. |
| **Luyện phát âm** | Đọc từ vào micro và nhận điểm cùng gợi ý; chỉ chấm từ đơn và cụm từ ngắn. |
| **Gamification** | XP theo từng hoạt động, hệ thống cấp độ, chuỗi ngày học, 10 huy hiệu, bảng xếp hạng top 20 theo XP tuần. |
| **Thống kê** | Biểu đồ quá trình học, tiến độ mục tiêu, độ chính xác theo chủ đề. |
| **Từ yếu** | Danh sách các từ hay nhầm để ôn lại có trọng tâm. |
| **Hồ sơ cá nhân** | Đổi tên hiển thị, mục tiêu học mỗi ngày, ảnh đại diện, cài đặt nhắc học (thông báo cục bộ). |

### Dành cho quản trị viên

Tài khoản có `role = admin` được chuyển thẳng vào phân hệ quản trị:

- **Tổng quan:** tổng số người dùng, tổng số từ vựng, số người học trong ngày.
- **Người dùng:** xem danh sách, tìm theo tên hoặc email, xem chi tiết, khóa hoặc mở khóa tài khoản.
- **Chủ đề:** thêm, sửa, ẩn hoặc hiện (chủ đề mới tạo mặc định ở trạng thái ẩn).
- **Từ vựng:** lọc theo chủ đề, thêm, sửa, xóa (có xác nhận), ẩn hoặc hiện; số từ của chủ đề (`totalWords`) được cập nhật nguyên tử bằng transaction.

Nội dung bị ẩn không xuất hiện ở bất kỳ tính năng học tập nào của học viên (danh sách, ôn tập, bài kiểm tra, phát âm, thống kê, nhắc học).

## 3. Công nghệ sử dụng

| Lớp | Công nghệ |
|---|---|
| Ứng dụng | Flutter (Dart), Material Design 3 |
| Quản lý trạng thái | Riverpod (`flutter_riverpod`) |
| Điều hướng | `go_router`, điều hướng theo vai trò (learner / admin) |
| Backend | Firebase Authentication, Cloud Firestore (gói Spark) |
| Lặp lại ngắt quãng | Gói Dart [`fsrs`](https://pub.dev/packages/fsrs), bọc trong lớp `FsrsService` ở tầng domain; không tự cài đặt công thức |
| Nhận dạng giọng nói | `speech_to_text` (dùng dịch vụ nhận dạng của hệ điều hành) |
| Đọc mẫu | `flutter_tts` |
| Nhận diện ngôn ngữ | `google_mlkit_language_id` (chạy trên thiết bị) |
| Biểu đồ | `fl_chart` |
| Nhắc học | `flutter_local_notifications`, `timezone` |
| Lưu cục bộ | `shared_preferences` |
| Kiểm thử | `flutter_test`, `fake_cloud_firestore` |
| Công cụ dữ liệu | Python 3, `firebase-admin` (nạp dữ liệu mẫu, đồng bộ bảng xếp hạng) |

Phiên bản cụ thể của từng gói nằm trong [`vocaboost_app/pubspec.yaml`](vocaboost_app/pubspec.yaml).

### Luồng chấm điểm phát âm

```
Ghi âm → nhận dạng giọng nói (STT)
       → kiểm tra độ tin cậy (thấp hơn ngưỡng: không chấm, yêu cầu đọc lại)
       → nhận diện ngôn ngữ bằng ML Kit (khác tiếng Anh: không chấm)
       → chuẩn hóa hai chuỗi (từ đích và kết quả nhận dạng)
       → khoảng cách Levenshtein
       → điểm số và gợi ý
```

Ngưỡng độ tin cậy là một hằng số cấu hình (giá trị khởi điểm, chưa tinh chỉnh bằng thực nghiệm quy mô lớn). Nếu thiết bị không trả về độ tin cậy, ứng dụng bỏ qua bước kiểm tra này và chỉ dùng khoảng cách Levenshtein.

### Quy ước thời gian

Thời điểm lưu trữ theo UTC. "Ngày học", chuỗi ngày học và việc reset tuần tính theo **giờ Việt Nam (UTC+7)**; tuần bắt đầu từ **thứ Hai 00:00**.

## 4. Kiến trúc và cấu trúc thư mục

Ứng dụng tổ chức theo **feature-first**, mỗi tính năng có ba tầng:

- `domain/` — mô hình và logic thuần Dart (FSRS, XP, cấp độ, chuỗi ngày học, chuẩn hóa văn bản, Levenshtein), **không phụ thuộc Flutter hay Firebase** nên kiểm thử được ngay.
- `data/` — repository truy cập Firestore.
- `presentation/` — màn hình và bộ điều khiển Riverpod.

```
vocaboost_project/
├── vocaboost_app/                 # Ứng dụng Flutter
│   ├── lib/
│   │   ├── core/                  # hằng số, router, theme, tiện ích, widget dùng chung
│   │   └── features/
│   │       ├── auth/              # đăng nhập, đăng ký, splash, giới thiệu
│   │       ├── vocabulary/        # chủ đề, từ vựng
│   │       ├── learning/          # học, ôn tập FSRS, bài kiểm tra, trang chủ
│   │       ├── pronunciation/     # luyện phát âm
│   │       ├── gamification/      # XP, cấp độ, huy hiệu, bảng xếp hạng, nhắc học
│   │       ├── statistics/        # thống kê, từ yếu
│   │       ├── profile/           # hồ sơ cá nhân
│   │       └── admin/             # phân hệ quản trị
│   ├── test/                      # kiểm thử đơn vị và widget
│   └── assets/images/             # logo, ảnh giới thiệu, ảnh nguồn của icon ứng dụng
├── firebase/
│   └── firestore.rules            # quy tắc bảo mật Firestore
└── tools/
    ├── seed/                      # dữ liệu mẫu và script nạp lên Firestore
    ├── leaderboard_sync.py        # tính bảng xếp hạng tuần (Admin SDK)
    └── secrets/                   # khóa dịch vụ: chỉ có trên máy phát triển, KHÔNG nằm trong repo
```

## 5. Mô hình dữ liệu Firestore

| Collection | Nội dung chính |
|---|---|
| `users/{uid}` | Hồ sơ, `role` (`learner` mặc định hoặc `admin`), `isDisabled`, XP, cấp độ, chuỗi ngày học, mục tiêu mỗi ngày |
| `users/{uid}/word_progress/{wordId}` | Trạng thái FSRS của từng từ (độ bền, độ khó, ngày ôn kế tiếp, số lần ôn, điểm phát âm tốt nhất) |
| `users/{uid}/sessions/{id}` | Mỗi phiên học (số từ, đúng/sai, XP, thời lượng, loại phiên) |
| `users/{uid}/badges/{badgeId}` | Huy hiệu đã đạt |
| `topics/{topicId}` | Chủ đề: tên Việt/Anh, biểu tượng, thứ tự, `totalWords`, `isActive` |
| `vocabularies/{topicId_word}` | Từ vựng: `word`, `meaning`, `ipa`, `exampleEn`, `exampleVi`, `topicId`, `partOfSpeech` (`n`/`v`/`adj`/`adv`), `cefr_level` (`A1`/`A2`/`B1`), `isActive` |
| `badges_master/{badgeId}` | Danh mục huy hiệu |
| `leaderboard/{uid}` | Bản chiếu công khai điểm XP tuần; ứng dụng **chỉ đọc** |

**Phân quyền (tóm tắt, chi tiết trong [`firebase/firestore.rules`](firebase/firestore.rules)):**

- Học viên chỉ đọc nội dung đang hiển thị (`isActive == true`) và chỉ đọc/ghi dữ liệu của chính mình.
- Học viên không thể tự đổi `role` hay `isDisabled`.
- Bảng xếp hạng chỉ đọc từ phía ứng dụng; không đọc hồ sơ `users` của người khác.
- Quản trị viên quản lý chủ đề, từ vựng và chỉ được cập nhật trường `isDisabled` của tài khoản người dùng.

## 6. Cài đặt và chạy ứng dụng

> **Quan trọng:** repo **không chứa** tệp cấu hình Firebase của dự án gốc. Bạn cần tạo dự án Firebase của riêng mình (miễn phí) theo các bước dưới đây.

### 6.1. Yêu cầu

- [Flutter SDK](https://docs.flutter.dev/get-started/install) bản stable có Dart tương thích với `environment` trong `pubspec.yaml` (Dart `^3.13.3`).
- Android Studio (hoặc Android SDK) và một thiết bị/máy ảo Android.
- Tài khoản Google để dùng Firebase.
- [Firebase CLI](https://firebase.google.com/docs/cli) và [FlutterFire CLI](https://firebase.flutter.dev/docs/cli) (`dart pub global activate flutterfire_cli`).
- Python 3.10+ (chỉ cần khi nạp dữ liệu mẫu hoặc chạy script bảng xếp hạng).

### 6.2. Lấy mã nguồn

```bash
git clone <URL-repo-của-bạn>
cd vocaboost_project/vocaboost_app
flutter pub get
```

### 6.3. Tạo và cấu hình dự án Firebase

1. Vào [Firebase Console](https://console.firebase.google.com/) và tạo một dự án mới (gói **Spark** là đủ).
2. **Authentication:** bật phương thức đăng nhập **Email/Password** và **Google**.
3. **Firestore Database:** tạo cơ sở dữ liệu, rồi triển khai quy tắc bảo mật từ [`firebase/firestore.rules`](firebase/firestore.rules) (dán vào tab *Rules* trong Console, hoặc dùng `firebase deploy --only firestore:rules`).
4. **Kết nối ứng dụng:** trong thư mục `vocaboost_app`, chạy:
   ```bash
   flutterfire configure
   ```
   Lệnh này đăng ký ứng dụng Android với dự án Firebase của bạn và sinh tệp `lib/firebase_options.dart`. Đảm bảo `google-services.json` của **dự án bạn vừa tạo** nằm ở `android/app/`.
5. **Đăng nhập Google:** thêm dấu vân tay **SHA-1** (và SHA-256) của khóa ký bạn dùng để chạy/đóng gói ứng dụng vào *Project settings → Your apps → Android* trong Firebase Console. Với khóa debug, lấy bằng:
   ```bash
   cd android && ./gradlew signingReport
   ```
   (Windows: `gradlew.bat signingReport`.) Không có bước này, đăng nhập Google sẽ thất bại.
6. Nếu Firestore báo lỗi *"The query requires an index"*, hãy mở đường dẫn trong thông báo để tạo chỉ mục tương ứng.

### 6.4. Tạo tài khoản quản trị

Tài khoản mới luôn là `learner`. Để có quản trị viên:

1. Đăng ký một tài khoản trong ứng dụng.
2. Trong Firebase Console → Firestore, mở `users/{uid}` của tài khoản đó và đổi trường `role` thành `admin`.

(Quy tắc bảo mật không cho phép người dùng tự nâng quyền từ ứng dụng.)

### 6.5. Chạy ứng dụng

```bash
flutter run
```

## 7. Nạp dữ liệu mẫu

Bộ dữ liệu mẫu (10 chủ đề, 500 từ, 10 huy hiệu) nằm trong `tools/seed/`:

| Tệp | Nội dung |
|---|---|
| `topics.json` | 10 chủ đề |
| `vocab_seed.csv` | 500 từ vựng |
| `badges.json` | 10 huy hiệu |
| `seed_firestore.py` | script kiểm tra và nạp lên Firestore |

**Bước 1 — Kiểm tra dữ liệu (không cần khóa, không ghi gì):**

```bash
cd tools/seed
pip install -r requirements.txt
python seed_firestore.py --dry-run
```

**Bước 2 — Nạp thật.** Cần khóa dịch vụ (service account) của **dự án Firebase của bạn**: *Project settings → Service accounts → Generate new private key*. Lưu tệp vào `tools/secrets/` (thư mục này bị `.gitignore`, tuyệt đối không commit):

```bash
python seed_firestore.py --key ../secrets/<tên-tệp-khóa>.json
```

Script hỏi xác nhận trước khi ghi. ID tài liệu cố định theo dạng `{topicId}_{từ}` nên chạy lại **ghi đè** chứ không tạo bản sao; việc này sẽ làm mất các chỉnh sửa trên dữ liệu mẫu đã thực hiện qua màn hình quản trị.

> Không dùng tùy chọn `--only-new` của script ở phiên bản hiện tại (chưa hoàn thiện).

**Về nguồn dữ liệu từ vựng:** danh sách từ được chọn theo chủ đề ở mức A1–B1; nội dung (nghĩa, phiên âm, câu ví dụ, mức CEFR) do mô hình ngôn ngữ hỗ trợ soạn và được rà soát thủ công theo mẫu. Mức CEFR mang tính tham khảo. Quản trị viên có thể sửa trực tiếp trong ứng dụng.

## 8. Bảng xếp hạng tuần

Ứng dụng **không ghi** vào `leaderboard`. Sau mỗi phiên học, ứng dụng chỉ tạo bản ghi trong `users/{uid}/sessions`. Script [`tools/leaderboard_sync.py`](tools/leaderboard_sync.py) (dùng Firebase Admin SDK) tính XP đã xác thực của tuần hiện tại rồi ghi bản chiếu vào `leaderboard/{uid}`; bản ghi của tuần cũ không còn điểm sẽ bị loại.

- Script cần khóa dịch vụ của dự án Firebase của bạn (cách lưu giống mục 7). Xem chú thích đầu tệp để biết tham số chạy.
- Có thể chạy thủ công hoặc đặt lịch (ví dụ bằng GitHub Actions; khi đó lưu khóa trong **GitHub Secrets** của repo, không đặt trong mã nguồn).
- Vì cập nhật định kỳ, bảng xếp hạng **không theo thời gian thực** và có thể chậm. Ứng dụng hiển thị ghi chú "Cập nhật định kỳ".

## 9. Kiểm thử và đóng gói APK

Chạy sau khi đã hoàn tất cấu hình Firebase ở mục 6:

```bash
cd vocaboost_app
flutter analyze
flutter test
```

Bộ kiểm thử gồm hơn 1.480 bài kiểm thử đơn vị và widget; phần dữ liệu dùng `fake_cloud_firestore` nên không gọi Firestore thật. Logic miền (FSRS, XP, cấp độ, chuỗi ngày học, chuẩn hóa văn bản, Levenshtein) đều có kiểm thử riêng.

Đóng gói bản phát hành Android:

```bash
flutter build apk --release
```

Tệp tạo ra nằm ở `build/app/outputs/flutter-apk/app-release.apk`. Nếu phân phối rộng rãi, hãy cấu hình khóa ký phát hành theo [hướng dẫn của Flutter](https://docs.flutter.dev/deployment/android#sign-the-app) và nhớ đăng ký SHA-1 của khóa đó vào Firebase (mục 6.3).

**Lưu ý hạn mức:** Firebase gói Spark có giới hạn số lượt đọc mỗi ngày. Ứng dụng đệm danh sách từ trong bộ nhớ 5 phút để giảm số lượt đọc, nên thay đổi ẩn/hiện từ của quản trị viên có thể hiển thị chậm tối đa 5 phút (kéo để làm mới ở trang chủ sẽ xóa đệm).

## 10. Bảo mật và dữ liệu nhạy cảm

Repo này **không chứa** (và không bao giờ nên chứa) các tệp sau:

| Tệp / thư mục | Vai trò |
|---|---|
| `google-services.json`, `GoogleService-Info.plist`, `lib/firebase_options.dart` | cấu hình kết nối Firebase của một dự án cụ thể |
| `serviceAccountKey*.json`, `*firebase-adminsdk*.json`, thư mục `tools/secrets/` | khóa quản trị (service account) |
| `.env`, `key.properties`, `*.jks`, `*.keystore` | biến môi trường, khóa ký ứng dụng |
| `android/local.properties` | đường dẫn cục bộ trên máy phát triển |

Khi sao chép hoặc đóng góp mã, hãy kiểm tra `git status` trước mỗi lần commit để chắc rằng không tệp nào ở trên bị thêm vào. **Khóa dịch vụ có toàn quyền với dự án Firebase của bạn**; nếu lỡ commit, hãy xóa khóa đó trong Console, tạo khóa mới và làm sạch lịch sử Git (chỉ xóa tệp ở commit mới là chưa đủ).

## 11. Hạn chế đã biết

- **Nền tảng:** chủ yếu phát triển và thử nghiệm trên **Android**. Mã nguồn Flutter dùng chung cho iOS nhưng chưa được kiểm thử trên iOS.
- **Nhận dạng giọng nói** dựa vào dịch vụ của hệ điều hành: độ chính xác phụ thuộc thiết bị, giọng nói và có thể cần kết nối mạng. Chỉ chấm từ đơn và cụm từ ngắn; ngưỡng độ tin cậy là giá trị khởi điểm.
- **Bảng xếp hạng** cập nhật định kỳ qua script, không thời gian thực.
- **Quy mô dữ liệu:** 500 từ trong 10 chủ đề; mức CEFR mang tính tham khảo.
- **Hạn mức Firebase gói miễn phí** có thể giới hạn số người dùng đồng thời trong cùng một ngày.
- Khi quản trị viên xóa một từ, tiến độ học của học viên với từ đó được giữ trong dữ liệu nhưng bị bỏ qua khi hiển thị.

## 12. Giấy phép

Mã nguồn thuộc một đồ án tốt nghiệp, được công khai để học tập và tham khảo. Hiện chưa gắn giấy phép mã nguồn mở; nếu muốn tái sử dụng cho mục đích khác, vui lòng mở một Issue trên repo để trao đổi.
