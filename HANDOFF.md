# 이어서 할 일 (2026-12-29 기준)

두 PC를 오가며 작업할 때 보는 메모. **작업 시작 전에 `git pull` 하고 `git log` 와 이 파일을 먼저 본다.**
커밋·푸시는 대표가 요청하면 Claude 가 직접 한다.

## 지금 상태

- 코드: `main` = `33b130f` **1.2.0 (15)** (`pubspec.yaml` `1.2.0+15`, `AppVersion.build = 15`). 미커밋 변경 없음.
- 검증(2026-12-29): `flutter test` 291개 통과.

| 버전 | 내용 | iOS | Android |
|---|---|---|---|
| 1.1.8 (13) | 위젯 크리스마스 모드, 다크 모드 | 출시 | 출시 |
| 1.1.9 (14) | 가구 여러 개·둥근 가구, 광고 20코인, 레벨 곡선 20+레벨×25, [받기] 선물 팝업 | 출시 (12-14 판매 준비됨) | 출시 (latest_build 14) |
| **1.2.0 (15)** | 아침 택배, 같은 가구 개수 제한 없음, 벽 장식 입체감, 미니미 톡 반응 | 12-14 Transporter 전송 → **이후 상태 확인 필요** | aab 빌드만 (12-14) → **이후 상태 확인 필요** |

Android 는 1.1.6 부터 Play **프로덕션**이다. 태그는 iOS `ios/v1.1.8+13`, Android `android/v1.1.8+13` 까지만 있다.

## 대표 확인이 필요한 것

1. **서버 SQL 2개 실행 여부** — 1.2.0 앱이 `open_parcel` 을 부르므로 출시 전에 실행해야 한다.
   - `supabase/migrations/20261214000000_morning_parcel.sql` (아침 택배)
   - `supabase/migrations/20261214000100_xmas_welcome_text.sql`
2. **1.2.0 (15) 출시 여부** (iOS 심사 제출·출시 / Play 업로드) → 출시되면 Supabase `app_updates` 의 `latest_build` 를 15로.
3. 태그 `ios/v1.1.9+14` `android/v1.1.9+14` `ios/v1.2.0+15` `android/v1.2.0+15` 를 만들지.

## 곧 할 일

- **크리스마스 시즌 끝 (1/10 23:59 한국 시간)**: 상점에서 한정템은 자동으로 숨겨지고, 산 것은 남는다. 1/7부터 마감 알림 팝업이 자동으로 뜬다. 앱 업데이트는 필요 없다. 위젯 크리스마스 모드도 같은 기간(`lib/data/season.dart`)이라 자동으로 꺼진다.
- 다음 기능 후보 (정리만 함): 한 달 돌아보기 카드(`lib/ui/room/room_share.dart` 재사용) · 루틴 템플릿 묶음 · 기분 한 칸 · 방 방문 + 응원 스티커 · 다음 계절 한정 아이템 · 함께하는 루틴(순위 없음).
  홈 화면 위젯(1.1.7)·크리스마스 한정(1.1.6)은 끝남.

## 실기기 확인 기록 없음 (루틴 공유, 1.1.4)

- [ ] 카카오톡이 있는 실제 폰: 친구 고르기 화면, 카드 모양, 카드 버튼으로 앱 열기
- [ ] 소셜 로그인 새 계정으로 초대 보상 창·30코인 (익명은 막혀서 위젯 테스트로만 확인)
- [ ] 폰에서 `https://alsdud110.github.io/haru_sari/i/?code=…` 열어 스토어 이동

---

## 참고

### 출시 절차 요약
1. `pubspec.yaml` 빌드 번호와 `lib/config.dart` `AppVersion.build` 를 **같이** 올린다 (`test/app_update_test.dart` 가 확인). 1.1.7 때 하나만 올려 Android 바이너리가 자기를 11로 알고 있다.
2. iOS: `flutter build ipa` → Transporter 전송 (Claude 가 할 수 있음). ASC 빌드 연결·제출은 대표 (이 Mac 에 ASC API 키 없음).
3. Android: `flutter build appbundle` (업로드 키 `android/key.properties`) → Play Console 업로드는 대표.
4. 새 서버 SQL 이 있으면 출시 전에 대표가 실행.
5. 출시 뒤 `app_updates` `latest_build` 올리기. iOS 스토어 값·AdMob 할 일은 `RELEASE_IOS.md`.

### 업데이트 안내 팝업 (`app_updates` 표)
앱을 켤 때 Supabase `app_updates` 를 확인해 팝업을 띄운다. 플랫폼마다 한 줄, Table Editor 에서 값만 바꾼다.

| 칸 | 하는 일 |
|---|---|
| `latest_build` | 이보다 낮은 빌드에 "나중에 / 업데이트" 팝업. 알릴 만한 버전이 출시된 뒤에만 올린다 |
| `min_build` | 이보다 낮은 빌드에 닫을 수 없는 팝업 (꼭 필요할 때만) |
| `message` | 팝업 본문 (비우면 기본 문구) |
| `store_url` | 업데이트 버튼이 여는 주소. 비우면 팝업이 안 뜬다 |

### 서버 SQL (`supabase/migrations/`)
| 파일 | 내용 | 실행 |
|---|---|---|
| `20261112`~`20261120` | 기본 표, 광고 보상, 방 공유, 업데이트 팝업 | 실행함 |
| `20261125000000_routine_shares.sql` | 루틴 공유·친구·코드 조회 하루 20회 제한 | 실행함 |
| `20261126000000_friend_alarms.sql` | 친구 루틴 알림 (모두 합쳐 5개) | 실행함 |
| `20261127000000_invite_rewards.sql` | 초대 보상 30코인 (익명 제외) | 실행함 |
| `20261129000000_mutual_friends.sql` | 친구 서로 맺기 | 실행함 |
| `20261201000000_xmas_season.sql` | 크리스마스 판매 기간 검사, 출석 20코인 | 실행함 |
| `20261210000000_growth.sql` | 광고 20코인, 레벨 곡선 | 실행함 |
| `20261214000000_morning_parcel.sql` | 아침 택배 (`open_parcel`) | **확인 필요** |
| `20261214000100_xmas_welcome_text.sql` | 크리스마스 안내 문구 | **확인 필요** |

남의 공유는 표를 직접 못 읽고 함수로 정해진 칸만 받는다. 앱이 보낸 값은 서버가 다시 검사한다.

### 루틴 공유 (1.1.4~1.1.5)
기획: `PLAN_FRIEND_SHARE.md`, `PLAN_FRIEND_SHARE_STEP1.md`. 시연 캡처: `demo/routine_share/index.html` (`docs/` 는 GitHub Pages 로 공개되므로 `demo/` 에 둠).

| 파일 | 하는 일 |
|---|---|
| `lib/data/friends.dart` | 초대 코드 규칙(`HARU-XXXX-XXXX`, 0·O·1·I·L 제외 8자), 공유 루틴·친구·알림 모델 |
| `lib/data/routine_sharing.dart` | 내 공유 상태, 바꾸면 2초 뒤 서버 스냅숏 갱신 |
| `lib/data/friend_alarm_sync.dart` | 친구 알림을 서버 친구 목록에 맞춤. iOS 예약 알림 64개 한도 → 내 알림 먼저, 친구 알림은 60개 안 남은 자리 |
| `lib/data/kakao_share.dart` | 카카오톡 공유·링크 받기·Android Install Referrer |
| `lib/ui/friends/` | 공유·친구 목록·구경·친구 루틴·초대 보상 화면 |
| `lib/config.dart` | `KakaoConfig`, `ShareCopy`(문구·링크는 여기서만), `AppVersion` |
| `docs/i/` · `docs/share/card.png` | 초대 링크 이동 페이지 · 카톡 카드 그림 (`dart run tool/make_share_card.dart`) |

- 공유로 보이는 것: 루틴 이름·이모지·시간·요일·카테고리, 닉네임, 입은 미니미. 메모·기록·달성률·레벨·코인은 서버로 안 보낸다.
- 초대 링크 `https://alsdud110.github.io/haru_sari/i/?code=XXXXXXXX` → iPhone App Store / Android Play(코드 포함) / PC 버튼+코드. 이동할 곳은 두 스토어로 고정.

### 카카오 개발자 콘솔
- 앱 "하루살이"(ID 1647466), 네이티브 앱 키 `5ca008b29b4d7516d31e55049ad7b6d9` (앱 안에 들어가는 공개값). **REST API 키·Client Secret 은 앱·저장소에 넣지 않는다.**
- iOS 번들 ID·Android 패키지 `com.harusari.app`, 앱스토어 ID `6834387060`, Android 키 해시 4개(업로드 키 `11rzsWdCyd8Ccd0PQlqTyMWk358=` + Play 앱 서명 키 3개).
- 로그인 KOE205 가 다시 나면: 카카오계정(이메일) 필수 동의를 끄지 않았는지 확인 (Supabase Kakao 프로바이더가 이메일을 요청한다).

### 크리스마스 한정 (1.1.6)
- 한정템 42종 (`lib/data/catalog.dart` `xmasItems`), 기간 `lib/data/season.dart`, 안내 팝업 `lib/ui/xmas_notice.dart`.
- 날짜 흉내 (개발 빌드만): `flutter run --dart-define=FAKE_NOW=2026-12-10T09:00`
- 에셋은 코드로 그린다: `dart run tool/draw_minimi.dart`, `flutter test tool/draw_furniture_test.dart`.

### 개발용 도구 (개발 빌드에서만)
- 로그인 화면 "개발용: 새 익명 계정으로 시작" — Supabase 익명 로그인. 운영 DB 에 익명 계정이 쌓이니 가끔 Authentication → Users 에서 Anonymous 를 지운다.
- 카카오톡 미리보기 — 카톡이 없는 기기에서 보내기를 누르면 카드 모습을 그려 보여 준다.
- 에뮬레이터에서 카톡 링크 받기 흉내:
  `adb shell am start -a android.intent.action.VIEW -d "kakao5ca008b29b4d7516d31e55049ad7b6d9://kakaolink?code=XXXXXXXX" com.harusari.app`
