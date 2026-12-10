# 제주 사이 — 2차 HTML 인터랙티브 시안

원본 `design.zip`의 **제주 사이** 브랜드, 크림색 배경·코발트블루·귤색 포인트, 제주 미니어처/로컬 이미지 자산을 참고하여 만든 사용자 흐름 프로토타입입니다.

## 실행

- `index.html`을 브라우저로 열어 주세요. 별도 빌드나 서버가 필요 없습니다.
- 단일 파일 버전 `Jeju_Sai_Prototype_V2.html`도 함께 제공됩니다.
- 모바일에서는 전체 화면으로, PC에서는 좌측 설명 + iPhone 목업으로 표시됩니다.

## 검토 가능한 화면

1. 첫 실행: 소개 → 여행 취향(복수 선택) → 지역/이동수단 → 게스트/데모 계정 선택
2. 개인화 홈: 기본 취향 유지, 날씨/컨디션/여행 시간에 따른 추천 변화
3. 로컬 발견: 상황 기반 정렬, 카테고리 필터, 장소 검색, 좋아요, 코스에 담기
4. 코스: 순서 개념도, 이동/체류 시간 *예시*, 날씨 플랜 A/B, 장소 추가/제외, 저장
5. 저장: 즐겨찾기와 저장한 코스 복원
6. 마이: 기본 설정 변경 및 클라우드 저장/복원 **모의 체험**

## 실제 구현 시 대응

| HTML 프로토타입 | UIKit + Storyboard 앱 |
|---|---|
| 온보딩 화면 | `OnboardingViewController`, `PreferencesViewController` |
| 홈 / 발견 / 코스 / 저장 / 마이 탭 | `UITabBarController` 및 개별 `UIViewController` |
| JS 추천/코스 정렬 | `RecommendationEngine`, `RoutePlanner` |
| 브라우저 `localStorage` | Core Data 및 경량 설정은 UserDefaults |
| 모의 클라우드 스냅샷 (별도 `localStorage` 키) | Firebase Authentication + Cloud Firestore |
| 샘플 날씨 토글 | WeatherKit |
| 이미지 위 경로 개념도 | MapKit + CoreLocation + 실제 지원 경로 조회 |

### 주의

- **실제 Firebase/Apple 로그인/WeatherKit/MapKit/Core Data는 연결되어 있지 않습니다.**
- 시안 속 장소 이름·설명은 장소 유형을 제안하기 위한 예시로, 확인된 실존 업소 목록이 아닙니다.
- 이동 시간/체류 시간/코스 지도는 연동된 지도 API의 실제 결과가 아닙니다.
- 사용자 취향/저장 코스/모의 클라우드 스냅샷은 브라우저 로컬 저장 공간에만 있습니다. 기기를 바꿔서 복원되지 않습니다.
- 실제 Firebase 구현에서는 사용자별 접근 권한 규칙, 로그인, 동기화 충돌 처리, 개인정보 처리 방침을 별도로 설계해 주세요.
- 이미지 파일은 사용자가 업로드한 원래 `design.zip`의 자산을 복사한 것입니다.
