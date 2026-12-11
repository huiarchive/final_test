# 🧳 가고 싶은 여행지 보관함 (Travel Wishlist)

한국관광공사 국문 관광정보 서비스(TourAPI)와 카카오지도(Kakao Map), Firebase를 연동하여 지역별 관광지를 탐색하고 나만의 가고 싶은 여행지를 저장·관리할 수 있는 **Flutter Web** 애플리케이션입니다.

> 🔗 **배포 페이지 (GitHub Pages):** https://huiarchive.github.io/final_test/

---

## ✨ 주요 기능

1. **회원가입 및 로그인 (Firebase Authentication)**
   * **이메일 ID, 비밀번호, 이름**을 입력해 계정을 생성하고 로그인할 수 있습니다.
   * 로그인 후 상단 앱바에 사용자의 이름이 실시간으로 표시되며, 계정별로 독립된 여행지 보관함이 제공됩니다.
2. **지역별 관광지 조회 (한국관광공사 TourAPI)**
   * 서울, 인천, 부산, 제주 등 전국 17개 시·도 지역을 선택해 관광지 목록(대표 이미지, 관광지명, 주소, 위·경도 좌표)을 조회합니다.
3. **지도 마커 시각화 (Kakao Maps SDK)**
   * 조회된 관광지 목록 또는 내 보관함의 여행지 좌표를 기반으로 카카오지도 위에 마커를 일괄 표시합니다.
   * 하단 목록에서 특정 관광지 카드를 클릭하면 지도 화면이 해당 위치로 자동 이동하며 장소명이 표시됩니다.
4. **개인별 여행지 찜하기 및 보관함 관리 (Cloud Firestore)**
   * 관심 있는 여행지의 하트(♥) 버튼을 눌러 찜하거나 취소할 수 있습니다.
   * Firestore 보안 규칙과 사용자 UID 기반 경로를 적용해 개인별 보관함 데이터가 분리·저장됩니다.

---

## 🛠️ 기술 스택

* **Frontend:** Flutter (Web), Dart
* **Map & Open API:** Kakao Maps JavaScript SDK, 한국관광공사 국문 관광정보 서비스 (`KorService2`)
* **Backend / BaaS:** Firebase Authentication, Cloud Firestore
* **Deployment:** GitHub Pages

---

## 📂 폴더 구조 및 DB 설계

### 주요 파일 구성
```text
travel_wishlist_app/
├── lib/
│   └── main.dart          # UI 구성, TourAPI 호출, Firebase 인증 및 Firestore 연동
├── web/
│   └── index.html         # Kakao Maps SDK 로드 및 지도/마커 제어 JavaScript 함수
└── pubspec.yaml           # 패키지 의존성 관리 (http, web, firebase_core, firebase_auth, cloud_firestore)
