# 제주사이 서버 일일 작업

프로젝트 `jeju-sai-dev-8a076`의 서울 리전에서 [Cloud Scheduler](https://console.cloud.google.com/cloudscheduler?project=jeju-sai-dev-8a076)가 Cloud Run 작업을 호출한다. 시간은 한국 시간이다. 저장소에 푸시하면 서버가 자동 배포되지는 않는다.

| 시각 | 작업 | 소스 | Firestore |
|---|---|---|---|
| 매일 08:00 | jeju-parking-daily | scripts/jeju_jobs/sync.py | parkingAvailability/jeju |
| 매일 08:15 | jeju-places-daily | scripts/jeju_jobs/places.py | places의 신규 문서 |

## 신규 장소

[지방행정 인허가 자료](https://file.localdata.go.kr/file/general_restaurants/info)에서 제주시와 서귀포시의 일반음식점, 숙박업, 휴게음식점 중 카페·편의점, 박물관·미술관, 공연장, 수영장, 일반야영장, 자동차야영장을 조회한다. 2026-12-14 이후 당일 포함 인허가된 정상 영업 건을 매일 다시 대조한다. 공원·산책로·주차장 등 별도 표준자료와 기존 장소의 변경·폐업은 이 작업 범위에서 제외한다.

- 관리번호, 상호, 주소, 읍면동, 제주 좌표를 확인한다. EPSG:5174 좌표는 경도·위도로 변환한다.
- 기존 관리번호는 건너뛴다. 동일 상호나 주소, 후보 간 중복은 보류한다. 같은 건물의 다른 매장도 보류될 수 있다.
- 문서 ID는 업종별 영문 접두사와 관리번호로 구성한다. 신규 생성 후 ID와 원본 관리번호를 재조회한다. 기존 문서의 필드는 수정하지 않는다.
- 후보가 있으면 중복 검사를 위해 places 전체에서 지정 필드를 조회하므로 문서 읽기 비용이 발생할 수 있다. 한 출처가 실패해도 나머지를 처리한 뒤 실패로 종료한다.
- Cloud Run 로그의 SOURCES는 읽은 원본 수, RESULT의 added는 신규, existing은 기존, held는 중복 의심 건수다. 주소·좌표 등 필수값이 빠져 후보에서 제외된 건은 held에 포함되지 않는다.

## 주차 정보

[한국교통안전공단 주차정보 제공 API](https://www.data.go.kr/data/15099883/openapi.do)의 제주 응답을 하루 한 번 조회한다. 조회 시점의 기록이므로 현재 빈자리로 단정하지 않는다. 서버는 Secret Manager의 지정 버전을 PARKING_KEY 환경 변수로 받는다. 개인 인증키를 앱·문서·로그·저장소에 넣지 않는다.

- checkedAt은 서버 조회 시각이다. 호출 실패 시 이전 문서가 남을 수 있으므로 조회 시각을 확인한다.
- sourceCount는 원본 건수, matchedCount는 연결 건수다. 제주 공영주차장 이름과 50m 이내 좌표로 한 곳만 식별할 수 있어야 한다.
- status는 noData(제주 응답 없음), unmatched(연결 가능한 값 없음), snapshot(연결값 있음) 중 하나다. byPlaceId의 값 0은 만차이며 ID가 없으면 정보가 없는 상태다.
- 기존 places의 parkingCapacity는 전체 면수다. 배포 JSON 및 앱 번들은 두 작업으로 자동 갱신되지 않는다.

## 운영 확인

[Cloud Run 작업](https://console.cloud.google.com/run/jobs?project=jeju-sai-dev-8a076)에서 실행 결과와 로그를 확인한다. Scheduler 성공은 실행 요청이 접수됐다는 의미다. 주차 작업은 VERIFIED, 신규 등록은 RESULT와 종료 상태를 함께 확인한다. 수동 실행은 실제 Firestore 쓰기를 발생시킨다.
