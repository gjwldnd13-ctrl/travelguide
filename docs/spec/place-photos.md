# 장소 사진 등록

Firebase Storage의 `jeju-sai-dev-8a076.firebasestorage.app` 버킷에서 공개할 사진만 관리한다.
사진은 장소명 대신 배포 JSON의 `documentId`와 `fields.id`가 같은지 대조하고 연결한다.

1. 실제 장소와 재배포 조건을 확인하고 아래에 출처를 기록한다.
2. 긴 변 1,200px JPEG를 `placeImages/<id>.jpg`에 등록한다. 공개 범위는 해당 폴더의 `jeju-`로 시작하는 영문 소문자·숫자·하이픈 이름의 JPEG 단건 조회다. 앱에서 목록 조회와 쓰기는 허용하지 않는다.
3. `PlacePhoto.available`에 ID를 추가한 뒤 앱을 다시 빌드한다. 기존 ID의 사진 교체는 앱 캐시가 갱신되면 반영된다. 사진 미등록 또는 다운로드 실패 시 분류별 대표 이미지가 표시된다.
4. 발견에서 해당 이름으로 검색하고 상세 및 저장 화면에서 같은 사진인지 확인한다.

## 첫 등록분

Bernard Gagnon 촬영, Wikimedia Commons, [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). 긴 변을 축소했다.

|장소|ID|원본|
|---|---|---|
|성산일출봉|jeju-visit-cont-000000000500349|[Seongsan Ilchulbong 01](https://commons.wikimedia.org/wiki/File:Seongsan_Ilchulbong_01.jpg)|
|제주돌문화공원|jeju-park-88fc8d18b2a4e917|[Jeju Stone Park 03](https://commons.wikimedia.org/wiki/File:Jeju_Stone_Park_03.jpg)|
|주상절리대|jeju-tourist-02a77e8b1325cb6b|[Daepo Jusangjeolli Cliff 01](https://commons.wikimedia.org/wiki/File:Daepo_Jusangjeolli_Cliff_01.jpg)|
