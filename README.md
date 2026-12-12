# TuneTrend

วิดีโอยอดนิยมบน YouTube แยกตามประเทศ ทั้งเพลงและหมวดอื่นๆ อัปเดตอัตโนมัติทุก 3 ชั่วโมง ใช้งานได้ทั้งเว็บและแอปมือถือ

- เว็บ: https://tunetrend.pdouvch.com
- Android: [Google Play](https://play.google.com/store/apps/details?id=com.tunetrend.tunetrend_mobile)
- API: https://tunetrend-api.onrender.com

## สารบัญ

- [Features](#features)
- [สถาปัตยกรรม](#สถาปัตยกรรม)
- [Tech Stack](#tech-stack)
- [โครงสร้าง Repository](#โครงสร้าง-repository)
- [เริ่มต้นใช้งานบนเครื่อง](#เริ่มต้นใช้งานบนเครื่อง)
- [Environment Variables](#environment-variables)
- [API](#api)
- [Background Workers](#background-workers)
- [การทดสอบและคุณภาพโค้ด](#การทดสอบและคุณภาพโค้ด)
- [Deployment](#deployment)
- [การตั้งค่าขณะรัน (Runtime Configuration)](#การตั้งค่าขณะรัน-runtime-configuration)
- [ประวัติเวอร์ชัน](#ประวัติเวอร์ชัน)

## Features

### ฟีเจอร์หลัก (ทุก Platform)

- **ชาร์ตตามประเทศ**: ไทย (TH), เกาหลีใต้ (KR), ญี่ปุ่น (JP), สหรัฐอเมริกา (US), สหราชอาณาจักร (GB)
- **4 แท็บสำหรับหมวดเพลง**
  - **Trending**: เพลงยอดนิยม เรียงตามยอดวิว (สูงสุด 30 อันดับ)
  - **New Releases**: เพลงที่ปล่อยภายใน 7 วัน
  - **Music Videos**: เฉพาะคลิปที่ระบบจัดว่าเป็น Official MV
  - **มาแรงจากการค้นหา (Most Searched)**: เพลงที่คนในประเทศนั้นค้นหาแล้วกดเล่นมากที่สุดใน 7 วัน (สูงสุด 30 อันดับ)
- **ค้นหา**: ค้นในชาร์ตที่ระบบมีอยู่ได้ทันทีโดยไม่ต้อง login (หมวดเพลงเป็นค่าเริ่มต้น เลือกหมวดอื่นได้) และค้นต่อบน YouTube ได้เมื่อ login แล้ว ระบบค้นบน YouTube ให้อัตโนมัติเมื่อผลในชาร์ตน้อยกว่า 5 รายการ ผลที่ได้จะถูกเก็บไว้ให้คนถัดไปค้นเจอในระบบ
  - จำกัดการค้นบน YouTube คนละ 10 ครั้ง/วัน (ผลจากแคช 24 ชม. ไม่นับ)
  - เมื่อ quota ของ YouTube ทั้งระบบในวันนั้นถึง 9,000 units ระบบจะปิดการค้นบน YouTube จนถึงเที่ยงคืนเวลาแปซิฟิก แสดงข้อความแจ้งผู้ใช้ และส่งอีเมลแจ้งผู้ดูแลวันละ 1 ฉบับ ส่วน worker ที่ซิงก์ชาร์ตยังทำงานตามปกติ
- **Login ด้วย Google** และ **Playlist ส่วนตัว**: สร้างได้ 50 playlist ต่อคน playlist ละไม่เกิน 200 เพลง แก้ชื่อ ลบ จัดลำดับ และเล่นต่อเนื่องทั้ง playlist ได้ ลบบัญชีพร้อม playlist ทั้งหมดได้จากเมนูบัญชี
- **ตัวกรองหมวดหมู่**: 13 หมวดของ YouTube (Gaming, Entertainment, Sports, Comedy ฯลฯ) มีแท็บ Trending และ New Releases เปิด/ปิดแยกรายประเทศได้ และระบบซ่อนหมวดที่ดึงข้อมูลไม่สำเร็จให้อัตโนมัติ
- **ป้ายประเภทวิดีโอ**: MV, Lyric, Audio Track, Cover, Live Performance, General
- **เล่นวิดีโอในแอป** ผ่าน YouTube embedded player อย่างเป็นทางการ ยอดวิวและรายได้ของครีเอเตอร์นับตามปกติ
- **คิวเล่นต่อเนื่อง (Autoplay)**: ถามครั้งแรกเมื่อวิดีโอจบ แล้วเล่นตัวถัดไปหลังนับถอยหลัง 5 วินาที
- **แชร์วิดีโอ** เป็นลิงก์หน้าเล่นของ TuneTrend พร้อมลิงก์ดาวน์โหลดแอป
- **2 ภาษา**: ไทย / อังกฤษ (ตรวจจากภาษาเครื่อง และเปลี่ยนเองได้)
- **ธีมสว่าง / มืด** (ตามระบบ หรือเลือกเอง)
- **Onboarding tour** แนะนำการใช้งานครั้งแรก และเปิดดูซ้ำได้
- **ฟอร์มติดต่อผู้พัฒนา**: ส่งด้วยอีเมลหรือเบอร์โทรไทย มี rate limit และ honeypot กันสแปม
- **หน้า About** และลิงก์สนับสนุนผ่าน Buy Me a Coffee

### Android (แอป Flutter บน Google Play)

| หัวข้อ          | รายละเอียด                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| สถานะ           | เผยแพร่บน Google Play แล้ว (`com.tunetrend.tunetrend_mobile`)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| เวอร์ชันระบบ    | Android 7.0 (API 24) ขึ้นไป, target API 36                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| ประเทศเริ่มต้น  | จำประเทศ แท็บ และหมวดที่เลือกล่าสุด (เปิดครั้งแรกเลือกจาก locale ของเครื่อง)                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| ฟีเจอร์เฉพาะแอป | Push notification (Firebase Cloud Messaging, topic `general`), หน้าปิดปรับปรุงและหน้าบังคับอัปเดตผ่าน Remote Config, splash animation (Lottie), pull-to-refresh, skeleton loading                                                                                                                                                                                                                                                                                                                                                                     |
| การเล่นวิดีโอ   | โทรศัพท์หมุนแนวนอนแล้วเข้าเต็มจออัตโนมัติ ส่วนแท็บเล็ตต้องกดปุ่มเต็มจอเอง · **ภาพลอย (PiP)**: กด home/สลับแอประหว่างวิดีโอกำลังเล่น วิดีโอย่อไปมุมจอและเล่นต่อ (Android 8.0 ขึ้นไป) · ถ้าแอปถูกซ่อนโดยไม่ได้ลอย (เช่น ปิดจอ) วิดีโอหยุด · **โหมดกระเป๋า**: ปุ่ม 🔒 ข้างปุ่มแชร์ ล็อกการแตะทั้งจอ (รวมปุ่ม back) หรี่จอต่ำสุดและเปิดจอค้าง วิดีโอยังเห็นและเล่นต่อ ปลดด้วยการกดค้าง 2 วินาที · **ตั้งเวลาปิด**: ปุ่ม ⏱ เลือก 15/30/45/60 นาที หรือจบเพลงนี้ ครบเวลาเสียงค่อยๆ เบาลง 10 วินาทีแล้วหยุด ปลดโหมดกระเป๋าให้จอดับเองได้ และไม่เล่นเพลงถัดไป |
| Monitoring      | Crashlytics, Analytics (`country_changed`, `category_selected`, `video_played`), Performance Monitoring                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| อัปเดต          | ผ่าน Google Play และรองรับ OTA patch ผ่าน Shorebird (เฉพาะ build ที่สร้างด้วย `shorebird release`)                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| แคช             | แคชรูป thumbnail ในเครื่อง ส่วนข้อมูลชาร์ตดึงใหม่ทุกครั้ง                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| ข้อจำกัด        | ใช้ได้เฉพาะเมื่อออนไลน์ · ไม่มี Discover carousel · ลิงก์แชร์ `/<ประเทศ>/watch/<id>` เปิดในแอปได้เมื่อ assetlinks.json มีลายนิ้วมือของ Play signing key                                                                                                                                                                                                                                                                                                                                                                                               |

### iOS

| หัวข้อ                       | รายละเอียด                                                                                                                            |
| ---------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| สถานะ                        | โค้ดแอป Flutter พร้อม build (`com.tunetrend.tunetrendMobile`) แต่**ยังไม่ได้เผยแพร่บน App Store**                                     |
| วิธีใช้ตอนนี้                | ผ่านเว็บใน Safari และติดตั้งเป็น PWA ได้ด้วย "Add to Home Screen" (เว็บแสดงวิธีทำให้อัตโนมัติ)                                        |
| ฟีเจอร์ของแอป (เมื่อเผยแพร่) | เหมือน Android ทุกข้อ รวมถึง push notification ผ่าน APNs                                                                              |
| ข้อจำกัด                     | หน้าบังคับอัปเดตยังลิงก์ไป Google Play · entitlement push ยังเป็น `development` · ต้องตั้ง APNs key ใน Firebase ก่อนถึงจะส่ง push ได้ |

### Web (Next.js บนมือถือ)

| หัวข้อ         | รายละเอียด                                                                                                                                                                                         |
| -------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| การเข้าใช้     | เบราว์เซอร์ทุกตัวบนมือถือ                                                                                                                                                                          |
| ประเทศเริ่มต้น | เลือกจาก `Accept-Language` ของเบราว์เซอร์ ทุกประเทศมี URL ของตัวเอง (เช่น `/th`, `/kr?tab=new&category=20`) จึงแชร์และ bookmark ได้                                                                |
| ติดตั้งแอป     | **Android**: modal และปุ่มชวนโหลดแอปจาก Google Play (manifest ประกาศ `prefer_related_applications` จึงไม่มีการติดตั้ง PWA บน Android) · **iOS**: ติดตั้งเป็น PWA ได้ · modal แสดงไม่เกินวันละครั้ง |
| Offline        | Service worker แคชเฉพาะ app shell จึงเปิดหน้าได้ตอนเน็ตหลุด แต่ไม่มีข้อมูลชาร์ตแบบ offline                                                                                                         |
| Layout         | รายการแบบ compact และเมนูแบบ drawer                                                                                                                                                                |
| ข้อจำกัด       | ไม่มี push notification · Discover carousel ไม่แสดงบนจอเล็ก · ข้อมูลอาจช้ากว่า backend สูงสุด 1 ชั่วโมงเพราะมีแคชฝั่ง server                                                                       |

### Desktop (Web บน Windows / macOS / Linux)

| หัวข้อ                | รายละเอียด                                                                                                                                                   |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| การเข้าใช้            | ผ่านเว็บในเบราว์เซอร์เท่านั้น **ไม่มีแอป desktop** (แอป Flutter รองรับเฉพาะ Android/iOS และ build บน macOS/Windows/Linux/Web จะ error ตอนเริ่ม Firebase)     |
| Layout หน้าเล่นวิดีโอ | player 75% + คิวด้านข้าง 25% ในหน้าจอเดียว ไม่ต้อง scroll                                                                                                    |
| ฟีเจอร์เฉพาะ desktop  | **Discover carousel**: วิดีโอฮิตข้ามหมวดและข้ามประเทศ เลื่อนอัตโนมัติทุก 3 วินาทีและหยุดเมื่อชี้เมาส์ · header มีปุ่ม About / ภาษา / ธีม / tour / โหลดแอปครบ |
| แชร์                  | ใช้ Web Share API ถ้าเบราว์เซอร์รองรับ ไม่งั้นคัดลอกลิงก์ลง clipboard                                                                                        |
| Monitoring            | Vercel Analytics และ Speed Insights                                                                                                                          |
| ข้อจำกัด              | ไม่มี push notification และไม่มีโหมด offline                                                                                                                 |

### ตารางเปรียบเทียบ

| ฟีเจอร์                                | Android |       iOS        | Web (มือถือ) |      Desktop (Web)      |
| -------------------------------------- | :-----: | :--------------: | :----------: | :---------------------: |
| ชาร์ต 5 ประเทศ / 3 แท็บ / ตัวกรองหมวด  |   ✅    |       ✅*        |      ✅      |           ✅            |
| เล่นวิดีโอ + Autoplay                  |   ✅    |       ✅*        |      ✅      |           ✅            |
| แชร์วิดีโอ                             |   ✅    |       ✅*        |      ✅      | ✅ (clipboard fallback) |
| ไทย / อังกฤษ, ธีมสว่าง/มืด, Onboarding |   ✅    |       ✅*        |      ✅      |           ✅            |
| ฟอร์มติดต่อ                            |   ✅    |       ✅*        |      ✅      |           ✅            |
| ค้นหา + แท็บมาแรงจากการค้นหา           |   ✅    |       ✅*        |      ✅      |           ✅            |
| Login Google + Playlist                |   ✅    |        ❌        |      ✅      |           ✅            |
| Discover carousel                      |   ❌    |        ❌        |      ❌      |           ✅            |
| URL แยกต่อหน้า (deep link / bookmark)  |   ❌    |        ❌        |      ✅      |           ✅            |
| Push notification                      |   ✅    |       ✅*        |      ❌      |           ❌            |
| หน้า Maintenance / Force update        |   ✅    |       ✅*        |      ❌      |           ❌            |
| Pull-to-refresh                        |   ✅    |       ✅*        |      ❌      |           ❌            |
| ติดตั้งแบบ PWA                         |   ❌    | ✅ (ผ่าน Safari) | iOS เท่านั้น |     ตามเบราว์เซอร์      |
| เปิดได้ตอน offline                     |   ❌    |        ❌        |  app shell   |        app shell        |
| OTA update (Shorebird)                 |   ✅    |       ✅*        |      –       |            –            |

\* ฟีเจอร์ของแอป iOS ที่ build ได้แล้วแต่ยังไม่ได้เผยแพร่บน App Store

## สถาปัตยกรรม

```
                 YouTube Data API v3
                         ▲  (worker ดึงตามรอบเวลา)
┌──────────────┐   REST  │                        SQL
│ Mobile app   │────────▶ Backend (Go / Fiber) ─────────▶ PostgreSQL
│ Flutter      │         │  - REST API (ชาร์ต, ค้นหา, login, playlist)
└──────┬───────┘         │  - background workers
       │ Firebase        │  - rate limit (Upstash Redis)
       ▼                 │  - อีเมลแจ้งเตือน (Resend)
   Firebase              ▲
                         │ fetch ฝั่ง server (แคช 1 ชม.)
               Web (Next.js บน Vercel) ◀──── Browser / PWA
```

- Backend **ไม่ได้เรียก YouTube ตอนมี request เข้ามา** แต่อ่านจากฐานข้อมูลที่ worker ซิงก์ไว้ล่วงหน้า จึงตอบเร็วและประหยัด quota ยกเว้น `/search/youtube` ที่ผู้ใช้ login แล้วสั่งค้นเอง ซึ่งมีแคชและเพดาน quota กำกับ
- เว็บเรียก backend จากฝั่ง server เท่านั้น URL ของ backend จึงไม่ไปถึงเบราว์เซอร์
- แอปมือถือเรียก backend ตรง โดยกำหนด URL ตอน build ด้วย `--dart-define`
- Backend แบ่งชั้นแบบ Clean Architecture: `domain` → `usecase` → `repository` → `delivery/http`

## Tech Stack

| ส่วน           | เทคโนโลยี                                                                                                                                                                         |
| -------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Backend        | Go 1.26, Fiber v2, GORM, PostgreSQL 15, Swagger (swaggo), Air (hot reload)                                                                                                        |
| Web            | Next.js 16 (App Router), React 19, TypeScript, Tailwind CSS 4, react-youtube, driver.js, Upstash Ratelimit                                                                        |
| Mobile         | Flutter (Dart ^3.13), Dio, youtube_player_iframe, showcaseview, cached_network_image, Lottie, Firebase (Crashlytics, Analytics, Performance, Remote Config, Messaging), Shorebird |
| Infrastructure | Render (backend), Vercel (web), Supabase (Postgres), Upstash (Redis REST), Resend (อีเมล), Google Play                                                                            |
| CI/CD          | GitHub Actions, Codecov, Dependabot, Husky + commitlint + lint-staged + Prettier                                                                                                  |

## โครงสร้าง Repository

```
tunetrend/
├── apps/
│   ├── backend/     # Go API + background workers
│   ├── frontend/    # เว็บ Next.js
│   └── mobile/      # แอป Flutter (Android / iOS)
├── .github/         # CI workflow + Dependabot
├── .husky/          # git hooks
└── package.json     # tooling ระดับ root (husky, commitlint, prettier)
```

## เริ่มต้นใช้งานบนเครื่อง

### สิ่งที่ต้องมี

- Go 1.26+, Docker (สำหรับ PostgreSQL)
- Node.js 22+
- Flutter stable (CI ใช้ 3.47.2) และ Android Studio / Xcode
- YouTube Data API v3 key

### 0. Root tooling

```bash
npm install          # ติดตั้ง husky, commitlint, prettier, lint-staged
```

### 1. Backend

```bash
cd apps/backend
./setup.sh           # สร้าง .env, เปิด Postgres ใน Docker, generate Swagger
```

แก้ `apps/backend/.env`:

- ใส่ `YOUTUBE_API_KEY`
- ให้ `DB_USER` / `DB_PASSWORD` ตรงกับ `docker-compose.yml` (`root` / `secretpassword`)

```bash
go run ./cmd/api     # หรือ `air` สำหรับ hot reload
curl localhost:8080/health
open http://localhost:8080/docs/index.html   # ต้องตั้ง SWAGGER_ENABLED=true
```

รอบแรกที่ start ระบบจะสร้างตาราง ใส่ค่าเริ่มต้น และซิงก์ข้อมูลจาก YouTube ให้อัตโนมัติ

### 2. Web

```bash
cd apps/frontend
./setup.sh           # สร้าง .env + npm install
npm run dev          # http://localhost:3000
```

### 3. Mobile

```bash
cd apps/mobile
./scripts/start.sh                    # เปิด emulator Android และรันแอปกับ backend local (10.0.2.2:8080)
./scripts/start.sh --with-backend     # start Postgres + backend ให้ด้วย
./scripts/start.sh --api https://tunetrend-api.onrender.com
./scripts/start.sh --help
```

หรือรันด้วยคำสั่ง Flutter โดยตรง:

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080   # Android emulator
flutter run --dart-define=API_BASE_URL=http://localhost:8080  # iOS simulator
```

Release build ใช้ได้เฉพาะ HTTPS เพราะไม่ได้เปิด cleartext traffic

## Environment Variables

### Backend (`apps/backend/.env`)

| ตัวแปร                                                                                 | จำเป็น | ค่าเริ่มต้น | คำอธิบาย                                                                                                                          |
| -------------------------------------------------------------------------------------- | :----: | ----------- | --------------------------------------------------------------------------------------------------------------------------------- |
| `DATABASE_URL`                                                                         |  ✅*   | –           | Postgres URI (ถ้าตั้งไว้จะใช้ตัวนี้ก่อน)                                                                                          |
| `DB_HOST`, `DB_USER`, `DB_PASSWORD`, `DB_NAME`, `DB_PORT`, `DB_SSLMODE`, `DB_TIMEZONE` |  ✅*   | –           | ใช้แทน `DATABASE_URL`                                                                                                             |
| `APP_PORT`                                                                             |        | `8080`      | พอร์ตที่ server listen                                                                                                            |
| `APP_ENV`                                                                              |        | –           | ตั้ง `prod` เพื่อให้ Swagger ใช้ `SWAGGER_HOST` และ https                                                                         |
| `SWAGGER_ENABLED`                                                                      |        | ปิด         | ตั้ง `true` เพื่อเปิด `/docs`                                                                                                     |
| `SWAGGER_HOST`                                                                         |        | –           | domain ที่แสดงใน Swagger ตอน prod                                                                                                 |
| `CORS_ALLOW_ORIGINS`                                                                   |        | `*`         | origin ที่อนุญาต คั่นด้วย comma                                                                                                   |
| `YOUTUBE_API_KEY`                                                                      |   ✅   | –           | YouTube Data API v3                                                                                                               |
| `UPSTASH_REDIS_REST_URL`, `UPSTASH_REDIS_REST_TOKEN`                                   |        | –           | ถ้าไม่ตั้ง API ฝั่งอ่านจะไม่จำกัด request และ `/contact` จะตอบ 503                                                                |
| `RESEND_API_KEY`, `CONTACT_EMAIL_TO`                                                   |        | –           | อีเมลแจ้งเตือนเมื่อมีข้อความ contact และเมื่อ quota YouTube ถึงเพดาน                                                              |
| `GOOGLE_CLIENT_IDS`                                                                    |        | –           | OAuth client id ที่ยอมรับเป็น audience ของ Google ID token คั่นด้วย comma (Web, Android, iOS) ถ้าไม่ตั้ง `/auth/google` จะตอบ 500 |
| `JWT_SECRET`                                                                           |        | –           | secret สำหรับ sign session JWT (HS256) ยาวอย่างน้อย 32 bytes ถ้าไม่ตั้ง endpoint ที่ต้อง login จะตอบ 500                          |
| `INTERNAL_PROXY_KEY`                                                                   |        | –           | ต้องตรงกับฝั่งเว็บ ใช้ยืนยันว่า request มาจากเว็บของเรา ถึงจะเชื่อ IP ผู้ใช้ที่เว็บส่งต่อมาใน `X-Forwarded-For`                   |
| `YOUTUBE_QUOTA_GUARD_UNITS`                                                            |        | `9000`      | เพดาน units/วัน ที่ถึงแล้วจะปิดการค้นบน YouTube                                                                                   |
| `YOUTUBE_SEARCH_PER_USER_DAILY`                                                        |        | `10`        | จำนวนครั้งที่ผู้ใช้หนึ่งคนค้นบน YouTube ได้ต่อวัน                                                                                 |

\* ต้องตั้งอย่างใดอย่างหนึ่ง

### Web (`apps/frontend/.env`)

| ตัวแปร                                               | ฝั่ง   | ค่าเริ่มต้น             | คำอธิบาย                                                               |
| ---------------------------------------------------- | ------ | ----------------------- | ---------------------------------------------------------------------- |
| `API_BASE_URL`                                       | server | `http://localhost:8080` | URL ของ backend (ห้ามใส่ prefix `NEXT_PUBLIC_`)                        |
| `UPSTASH_REDIS_REST_URL`, `UPSTASH_REDIS_REST_TOKEN` | server | –                       | rate limit ของเว็บ                                                     |
| `NEXT_PUBLIC_INSTALL_ANDROID_MODE`                   | client | `play-store`            | `play-store` / `pwa` / `disabled`                                      |
| `NEXT_PUBLIC_INSTALL_IOS_MODE`                       | client | `pwa`                   | `app-store` / `pwa` / `disabled`                                       |
| `NEXT_PUBLIC_PLAY_STORE_URL`                         | client | ลิงก์ Play Store ของแอป |                                                                        |
| `NEXT_PUBLIC_APP_STORE_URL`                          | client | ว่าง                    | ต้องตั้งก่อนใช้โหมด `app-store`                                        |
| `NEXT_PUBLIC_GOOGLE_CLIENT_ID`                       | client | ว่าง                    | Web OAuth client id ถ้าไม่ตั้งจะซ่อนปุ่ม login และฟีเจอร์ที่ต้อง login |
| `INTERNAL_PROXY_KEY`                                 | server | –                       | ค่าเดียวกับฝั่ง backend                                                |

ค่า `NEXT_PUBLIC_*` ถูกฝังตอน build เปลี่ยนแล้วต้อง build หรือ deploy ใหม่

### Mobile (`--dart-define`)

| ตัวแปร                    | ค่าเริ่มต้น            | คำอธิบาย                                                                                              |
| ------------------------- | ---------------------- | ----------------------------------------------------------------------------------------------------- |
| `API_BASE_URL`            | `http://10.0.2.2:8080` | URL ของ backend                                                                                       |
| `GOOGLE_SERVER_CLIENT_ID` | ว่าง                   | Web OAuth client id (เป็น audience ของ ID token) ถ้าไม่ตั้งจะซ่อน login, playlist และการค้นบน YouTube |
| `GOOGLE_IOS_CLIENT_ID`    | ว่าง                   | iOS OAuth client id (ใช้เฉพาะ iOS)                                                                    |

Login บน Android ต้องสร้าง OAuth client แบบ Android ใน Google Cloud Console สำหรับ package `com.tunetrend.tunetrend_mobile` แยกตาม SHA-1 ของ debug keystore, upload key และ Play App Signing key (ดูได้ใน Play Console → App integrity) CI ส่ง `GOOGLE_SERVER_CLIENT_ID` จาก GitHub Actions variable ชื่อเดียวกัน

## API

Response ทุกเส้นเป็นรูป `{ "success": true, "data": ... }` หรือ `{ "success": false, "error": "..." }`

| Method               | Path                                  | Query / Body                                       | คำอธิบาย                                         |
| -------------------- | ------------------------------------- | -------------------------------------------------- | ------------------------------------------------ |
| GET                  | `/health`                             | –                                                  | ตรวจสถานะ API และฐานข้อมูล                       |
| GET                  | `/trends`                             | `country`, `category`                              | ชาร์ตยอดนิยม (ไม่ใส่ `category` = หมวดเพลง)      |
| GET                  | `/trends/new`                         | `country`, `category`                              | เผยแพร่ภายใน 7 วัน                               |
| GET                  | `/trends/mv`                          | `country`                                          | เฉพาะ Official MV                                |
| GET                  | `/categories`                         | `country`                                          | หมวดหมู่ที่เปิดใช้งานในประเทศนั้น                |
| GET                  | `/discover`                           | –                                                  | วิดีโอฮิตไม่เกิน 2 รายการต่อหมวด รวมทุกประเทศ    |
| POST                 | `/contact`                            | `name`, `message`, `contactEmail`, `contactPhone`  | ส่งข้อความหาผู้พัฒนา                             |
| GET                  | `/trends/searched`                    | `country`                                          | เพลงที่ถูกค้นหาแล้วกดเล่นมากที่สุดใน 7 วัน       |
| GET                  | `/search`                             | `q`, `country`, `category`                         | ค้นในชาร์ตของระบบ (`q` ยาว 2–100 ตัวอักษร)       |
| GET                  | `/search/youtube` 🔒                  | `q`, `country`, `category`                         | ค้นบน YouTube ตอบ `items`, `remaining`, `cached` |
| POST                 | `/search/hit`                         | `videoId`, `country`, `q`                          | นับคะแนนเมื่อกดเล่นจากผลค้นหา                    |
| POST                 | `/auth/google`                        | `idToken`                                          | แลก Google ID token เป็น session JWT             |
| GET / DELETE         | `/me` 🔒                              | –                                                  | ข้อมูลผู้ใช้ / ลบบัญชีพร้อม playlist ทั้งหมด     |
| GET / POST           | `/me/playlists` 🔒                    | `name`                                             | รายการ playlist / สร้างใหม่                      |
| GET / PATCH / DELETE | `/me/playlists/:id` 🔒                | `name`                                             | ดู (พร้อมเพลง) / แก้ชื่อ / ลบ                    |
| POST                 | `/me/playlists/:id/items` 🔒          | `videoId`, `title`, `channelTitle`, `thumbnailUrl` | เพิ่มเพลง (ซ้ำได้ `409`)                         |
| DELETE               | `/me/playlists/:id/items/:videoId` 🔒 | –                                                  | เอาเพลงออก                                       |
| PUT                  | `/me/playlists/:id/order` 🔒          | `videoIds`                                         | จัดลำดับใหม่ (ต้องเป็นเพลงชุดเดิมครบทุกตัว)      |

- `country` มีค่าเริ่มต้นเป็น `TH` · ส่ง `category` ที่ระบบไม่รู้จักจะได้ `400`
- 🔒 ต้องส่ง `Authorization: Bearer <JWT>` ที่ได้จาก `/auth/google` (อายุ 30 วัน) ไม่งั้นได้ `401` · playlist ของคนอื่นตอบ `404`
- `/search/youtube` ตอบ error `user_limit` (429), `quota_exhausted` / `search_unavailable` (503) หรือ `youtube_error` (502) พร้อม `retryAt` และ `remaining`
- Rate limit: กลุ่ม GET 60 request/นาที/IP · `/contact` 5 ครั้ง/10 นาที/IP · `/search` และ `/search/youtube` 30 ครั้ง/นาที/IP · `/search/hit` 60 ครั้ง/นาที/IP · `/auth/google` 10 ครั้ง/นาที/IP
- IP ที่ใช้นับ: IP ตัวขวาสุดใน `X-Forwarded-For` (ที่ proxy ของ Render เติมให้) ยกเว้น request จากเว็บที่ส่ง `X-Internal-Key` ตรงกับ `INTERNAL_PROXY_KEY` ถึงจะใช้ IP ตัวซ้ายสุดที่เว็บส่งต่อมา
- เอกสาร API ฉบับเต็ม: Swagger ที่ `/docs/index.html`

## Background Workers

Worker รันอยู่ใน process เดียวกับ API ทำงานทันทีเมื่อ start แล้ววนตามรอบที่ตั้งไว้ในตาราง `worker_settings`

| Job                          | รอบเริ่มต้น | หน้าที่                                               |
| ---------------------------- | ----------- | ----------------------------------------------------- |
| `youtube_sync`               | 3 ชม.       | ซิงก์ชาร์ตเพลงทุกประเทศ (มี advisory lock กันรันซ้อน) |
| `<category>_videos` (13 job) | 3 ชม.       | ซิงก์ชาร์ตของแต่ละหมวด                                |
| `video_category_sync`        | 24 ชม.      | ซิงก์รายชื่อหมวดและคำนวณสถานะเปิด/ปิด                 |
| category resume              | 7 วัน       | ลองซิงก์หมวดที่ระบบปิดอัตโนมัติอีกครั้ง               |
| api log cleanup              | 24 ชม.      | ลบ `api_logs` ที่เก่ากว่า 14 วัน                      |
| `search_video_refresh`       | 6 ชม.       | อัปเดตยอดวิวของวิดีโอจากผลค้นหาที่ถูกกดเล่นใน 7 วัน   |

ทุกการเรียก YouTube API (รวมของ worker) ถูกนับลง Redis key `yt:quota:{วันที่ตามเวลาแปซิฟิก}` เพื่อใช้กับเพดาน `YOUTUBE_QUOTA_GUARD_UNITS` เพดานนี้กั้นเฉพาะการค้นหาของผู้ใช้ ไม่กั้น worker

หมวดที่ดึงข้อมูลล้มเหลวต่อเนื่องเกิน grace period (24 ชม.) จะถูกซ่อนอัตโนมัติ (`deactivated_reason = auto_fetch_failure`) และเปิดกลับเองเมื่อซิงก์สำเร็จ หมวดที่แอดมินปิดเองด้วยค่า reason อื่น ระบบจะไม่เปิดคืนให้

## การทดสอบและคุณภาพโค้ด

```bash
# Backend
cd apps/backend && go vet ./... && go test ./...

# Web
cd apps/frontend && npm run lint && npm run build

# Mobile
cd apps/mobile && flutter analyze && flutter test
```

- Commit message ต้องเป็นแบบ [Conventional Commits](https://www.conventionalcommits.org/) (ตรวจด้วย commitlint ทั้ง local และบน PR)
- pre-commit รัน ESLint (frontend), Prettier และ `gofmt` เฉพาะไฟล์ที่ stage
- CI (`.github/workflows/ci.yml`) รันเมื่อมี PR หรือ push เข้า `main`: commitlint, frontend lint + build, backend vet + build + test + coverage (Codecov)

## Deployment

| ส่วน     | แพลตฟอร์ม                 | วิธี deploy                                                                                                                                                                  |
| -------- | ------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Database | Supabase (PostgreSQL)     | schema สร้างอัตโนมัติด้วย GORM AutoMigrate เมื่อ backend start                                                                                                               |
| Backend  | Render                    | deploy อัตโนมัติจาก `main` · root `apps/backend` · build `go build -o app ./cmd/api` · start `./app` · health check `/health`                                                |
| Web      | Vercel                    | deploy อัตโนมัติจาก `main` · root `apps/frontend` · มี preview deployment ทุก PR                                                                                             |
| Android  | Google Play               | GitHub Actions → **CI → Run workflow** (job `mobile-release`) ได้ `.aab` / `.apk` ที่ sign แล้ว พร้อม debug symbols หรือใช้ `shorebird release android` ถ้าต้องการ OTA patch |
| iOS      | App Store (ยังไม่เผยแพร่) | `flutter build ipa` หรือ `shorebird release ios`                                                                                                                             |

ข้อควรรู้:

- **Backend รันแค่ 1 instance** เพราะ worker หมวดหมู่ไม่มี lock กันรันซ้ำ
- บนแพลนที่ service หลับเมื่อไม่มีคนใช้ worker จะหยุดด้วย ข้อมูลจึงไม่อัปเดตจนกว่า service จะถูกปลุก
- Mobile release ต้องเพิ่มเลข build ใน `apps/mobile/pubspec.yaml` (`version: X.Y.Z+N`) ทุกครั้ง
- GitHub Secrets ที่ต้องมีสำหรับ `mobile-release`: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS` (และ `CODECOV_TOKEN` สำหรับ coverage)
- Build แบบ `--obfuscate` ต้องอัปโหลด debug symbols ไป Crashlytics ถึงจะอ่าน stack trace ได้

## การตั้งค่าขณะรัน (Runtime Configuration)

| ต้องการ                          | ทำที่                                                                                    | ต้อง restart backend |
| -------------------------------- | ---------------------------------------------------------------------------------------- | :------------------: |
| ปิดแอปมือถือชั่วคราว             | Firebase Remote Config `is_maintenance = true`                                           |          –           |
| บังคับอัปเดตแอป                  | Firebase Remote Config `min_app_version = X.Y.Z`                                         |          –           |
| ส่ง push notification            | Firebase Messaging → topic `general`                                                     |          –           |
| ซ่อนหมวดในประเทศใดประเทศหนึ่ง    | `UPDATE video_categories SET is_active = false, deactivated_reason = 'manual' WHERE ...` |          ❌          |
| เปลี่ยนรอบซิงก์หรือรายชื่อประเทศ | ตาราง `worker_settings`                                                                  |          ✅          |
| เพิ่มหมวดหมู่ใหม่                | `INSERT INTO category_video_configs (category_id, table_name, label) ...`                |          ✅          |

การเพิ่มประเทศใหม่ต้องแก้ทั้ง `worker_settings.countries`, `apps/backend/internal/usecase/discover_usecase.go`, `apps/frontend/lib/countries.ts` และ `apps/mobile/lib/constants/countries.dart`

## ประวัติเวอร์ชัน

เวอร์ชันอยู่ที่ `package.json` ที่ root — **แก้โค้ดทุกครั้งต้องขึ้นเวอร์ชัน + เพิ่มแถวบนสุดของตารางนี้** · semver: แก้บั๊ก = เลขท้าย · เพิ่ม/เปลี่ยนการทำงาน = เลขกลาง · เปลี่ยนใหญ่ = เลขหน้า

| เวอร์ชัน | วันที่   | สรุป                                                                                                                                                                                                                                                                                 |
| -------- | -------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 1.2.0    | 12/12/26 | แอปมือถือ: จำประเทศ/แท็บ/หมวด · ตั้งเวลาปิดเพลง (ลดเสียงแล้วหยุด ไม่ autoplay ต่อ) · แตะ notification ที่มี custom data `videoId` (+`country`/`tab`/`title`) เปิดเพลงในแอป · Android App Links สำหรับ `/<ประเทศ>/watch/<id>` · เว็บ: `/.well-known/assetlinks.json` · mobile 1.2.0+5 |
| 1.1.0    | 12/12/26 | แอปมือถือ: ภาพลอย (PiP) บน Android 8.0+ · โหมดกระเป๋า (ล็อกจอ หรี่จอ กดค้าง 2 วิปลด) · หยุดวิดีโอเมื่อแอปถูกซ่อนโดยไม่ได้ลอย · แก้ theme ให้ compile กับ google_fonts 9 · compileSdk 37 · mobile 1.1.0+4                                                                             |
| 1.0.0    | —        | เวอร์ชันก่อนเริ่มบันทึกตาราง · เวอร์ชันส่วนย่อยตอนนี้: frontend 0.1.0 · mobile 1.0.1+3 (`pubspec.yaml`)                                                                                                                                                                              |
