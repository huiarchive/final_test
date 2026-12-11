import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

// =========================================================
// 1. 설정값 입력 (Firebase 웹 앱 설정 & 공공데이터포털 Decoding 키)
// =========================================================
const String tourApiKey = 'b2d8f3d6a6dd0e285169d5ad17955894fbbc64c9aabbcfb3f97529b7525159b2';

const FirebaseOptions manualFirebaseOptions = FirebaseOptions(
  apiKey: "AIzaSyAEvxUKxrkQvFuJ7hDWPXfWbSXOxiX8x_c",
  authDomain: "travel-wishlist-app-fc6c1.firebaseapp.com",
  projectId: "travel-wishlist-app-fc6c1",
  storageBucket: "travel-wishlist-app-fc6c1.firebasestorage.app",
  messagingSenderId: "775257992755",
  appId: "1:775257992755:web:21a7adbd8ce613e6fd7d46"
);

// =========================================================
// 2. JavaScript(카카오지도) 연동 함수 선언
// =========================================================
@JS('updateKakaoMap')
external void _jsUpdateKakaoMap(JSString markersJson);

@JS('focusKakaoMarker')
external void _jsFocusKakaoMarker(JSNumber lat, JSNumber lng, JSString title);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: manualFirebaseOptions);
  runApp(const TravelWishlistApp());
}

class TravelWishlistApp extends StatelessWidget {
  const TravelWishlistApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '가고 싶은 여행지 보관함',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
      ),
      // 로그인 상태에 따라 로그인 화면 또는 메인 화면으로 자동 전환
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasData) {
            return HomePage(user: snapshot.data!);
          }
          return const AuthPage();
        },
      ),
    );
  }
}

// =========================================================
// 3. 관광지 데이터 모델
// =========================================================
class TourSpot {
  final String contentId;
  final String title;
  final String address;
  final String imageUrl;
  final double lat; // mapy (위도)
  final double lng; // mapx (경도)

  TourSpot({
    required this.contentId,
    required this.title,
    required this.address,
    required this.imageUrl,
    required this.lat,
    required this.lng,
  });

  factory TourSpot.fromApi(Map<String, dynamic> json) {
    String rawImg = (json['firstimage'] ?? '').toString();
    // 웹 혼합 콘텐츠 차단 방지를 위해 http -> https 변환
    if (rawImg.startsWith('http://')) {
      rawImg = rawImg.replaceFirst('http://', 'https://');
    }
    return TourSpot(
      contentId: (json['contentid'] ?? '').toString(),
      title: (json['title'] ?? '이름 없음').toString(),
      address: (json['addr1'] ?? '주소 정보 없음').toString(),
      imageUrl: rawImg,
      lat: double.tryParse((json['mapy'] ?? '0').toString()) ?? 0.0,
      lng: double.tryParse((json['mapx'] ?? '0').toString()) ?? 0.0,
    );
  }

  factory TourSpot.fromFirestore(Map<String, dynamic> data) {
    return TourSpot(
      contentId: (data['contentId'] ?? '').toString(),
      title: (data['title'] ?? '').toString(),
      address: (data['address'] ?? '').toString(),
      imageUrl: (data['imageUrl'] ?? '').toString(),
      lat: (data['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (data['lng'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toMap() => {
        'contentId': contentId,
        'title': title,
        'address': address,
        'imageUrl': imageUrl,
        'lat': lat,
        'lng': lng,
      };
}

// =========================================================
// 4. 로그인 / 회원가입 화면 (이메일 ID, PW, 이름)
// =========================================================
class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();

  bool _isLoginMode = true;
  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final name = _nameController.text.trim();

    if (email.isEmpty || password.isEmpty || (!_isLoginMode && name.isEmpty)) {
      setState(() => _errorMessage = '모든 항목을 입력해 주세요.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (_isLoginMode) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        // 회원가입 처리
        final credential =
            await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        final user = credential.user;
        if (user != null) {
          // 1) Auth 프로필에 이름 저장
          await user.updateDisplayName(name);
          // 2) Firestore users/{uid} 문서에도 이름 저장 (즉시 조회용)
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .set({
            'name': name,
            'email': email,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _errorMessage = e.message ?? '인증 오류가 발생했습니다.');
    } catch (e) {
      setState(() => _errorMessage = '오류: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.travel_explore, size: 48, color: Colors.teal),
                  const SizedBox(height: 12),
                  Text(
                    _isLoginMode ? '여행지 보관함 로그인' : '여행지 보관함 회원가입',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 20),
                  if (!_isLoginMode) ...[
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: '이름',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: '이메일 ID',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.email),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: '비밀번호 (6자 이상)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.lock),
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: _isLoading ? null : _submit,
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_isLoginMode ? '로그인' : '회원가입'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _isLoginMode = !_isLoginMode;
                        _errorMessage = null;
                      });
                    },
                    child: Text(
                      _isLoginMode ? '계정이 없으신가요? 회원가입' : '이미 계정이 있나요? 로그인',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =========================================================
// 5. 카카오지도 웹 뷰 위젯
// =========================================================
class KakaoMapWidget extends StatefulWidget {
  const KakaoMapWidget({super.key});

  @override
  State<KakaoMapWidget> createState() => _KakaoMapWidgetState();
}

class _KakaoMapWidgetState extends State<KakaoMapWidget> {
  static bool _isRegistered = false;

  @override
  void initState() {
    super.initState();
    if (!_isRegistered) {
      ui_web.platformViewRegistry.registerViewFactory(
        'kakao-map-view',
        (int viewId) {
          final div = web.document.createElement('div') as web.HTMLDivElement;
          div.id = 'kakao-map';
          div.style.width = '100%';
          div.style.height = '100%';
          return div;
        },
      );
      _isRegistered = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return const HtmlElementView(viewType: 'kakao-map-view');
  }
}

// =========================================================
// 6. 메인 화면 (지역별 조회 + 카카오지도 + 개인 보관함)
// =========================================================
class HomePage extends StatefulWidget {
  final User user;
  const HomePage({super.key, required this.user});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // 한국관광공사 지역 코드
  final Map<String, String> _areaCodes = const {
    '1': '서울',
    '2': '인천',
    '3': '대전',
    '4': '대구',
    '5': '광주',
    '6': '부산',
    '7': '울산',
    '8': '세종',
    '31': '경기도',
    '32': '강원특별자치도',
    '33': '충청북도',
    '34': '충청남도',
    '35': '경상북도',
    '36': '경상남도',
    '37': '전북특별자치도',
    '38': '전라남도',
    '39': '제주도',
  };

  String _selectedAreaCode = '1'; // 기본: 서울
  int _selectedTab = 0; // 0: 지역별 탐색, 1: 내 보관함
  bool _isLoadingApi = false;
  List<TourSpot> _searchResults = [];
  String? _apiError;

  // 사용자별 개인 보관함 컬렉션 경로: users/{uid}/wishlist
  CollectionReference get _wishlistRef =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .collection('wishlist');

  @override
  void initState() {
    super.initState();
    _fetchTourSpots();
  }

  // 한국관광공사 지역기반 관광정보 조회 API 호출
  Future<void> _fetchTourSpots() async {
    setState(() {
      _isLoadingApi = true;
      _apiError = null;
    });

    try {
      // KorService2 엔드포인트 사용 (구버전 키인 경우 KorService1/areaBasedList1 로 변경)
      final uri = Uri.https(
        'apis.data.go.kr',
        '/B551011/KorService2/areaBasedList2',
        {
          'serviceKey': tourApiKey,
          'numOfRows': '20',
          'pageNo': '1',
          'MobileOS': 'WEB',
          'MobileApp': 'TravelWishlistApp',
          '_type': 'json',
          'arrange': 'O', // 제목순(대표이미지 있는 항목 우선)
          'areaCode': _selectedAreaCode,
          'contentTypeId': '12', // 12: 관광지
        },
      );

      final response = await http.get(uri);
      if (response.statusCode != 200) {
        throw Exception('HTTP 오류: ${response.statusCode}');
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      final items = decoded['response']?['body']?['items'];

      List<TourSpot> spots = [];
      if (items is Map && items['item'] is List) {
        spots = (items['item'] as List)
            .map((e) => TourSpot.fromApi(e as Map<String, dynamic>))
            .where((spot) => spot.lat != 0.0 && spot.lng != 0.0)
            .toList();
      }

      setState(() => _searchResults = spots);

      // 현재 탭이 '지역별 탐색'이면 지도에 즉시 반영
      if (_selectedTab == 0) {
        _syncMapMarkers(spots);
      }
    } catch (e) {
      setState(() => _apiError = '데이터를 불러오지 못했습니다: $e');
    } finally {
      if (mounted) setState(() => _isLoadingApi = false);
    }
  }

  // 카카오지도에 마커 전달
  void _syncMapMarkers(List<TourSpot> spots) {
    final jsonList = spots
        .map((s) => {'title': s.title, 'lat': s.lat, 'lng': s.lng})
        .toList();
    _jsUpdateKakaoMap(jsonEncode(jsonList).toJS);
  }

  // 찜하기 / 찜 취소 토글
  Future<void> _toggleWishlist(TourSpot spot, bool isCurrentlySaved) async {
    final docRef = _wishlistRef.doc(spot.contentId);
    if (isCurrentlySaved) {
      await docRef.delete();
    } else {
      await docRef.set({
        ...spot.toMap(),
        'savedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('가고 싶은 여행지 보관함'),
        actions: [
          // 로그인한 사용자 이름 실시간 표시
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .doc(widget.user.uid)
                .snapshots(),
            builder: (context, snapshot) {
              final userData = snapshot.data?.data() as Map<String, dynamic>?;
              final firestoreName = userData?['name'] as String?;
              final displayName =
                  firestoreName ?? widget.user.displayName ?? '여행자';
              return Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Chip(
                    avatar: const Icon(Icons.person, size: 18),
                    label: Text('$displayName님'),
                  ),
                ),
              );
            },
          ),
          IconButton(
            tooltip: '로그아웃',
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _wishlistRef.orderBy('savedAt', descending: true).snapshots(),
        builder: (context, wishlistSnapshot) {
          final wishlistSpots = wishlistSnapshot.data?.docs
                  .map((doc) => TourSpot.fromFirestore(
                      doc.data() as Map<String, dynamic>))
                  .toList() ??
              [];
          final savedIds = wishlistSpots.map((e) => e.contentId).toSet();

          // 현재 탭에 따라 표시할 목록 결정
          final activeSpots = _selectedTab == 0 ? _searchResults : wishlistSpots;

          return Column(
            children: [
              // 상단 컨트롤 바 (탭 전환 + 지역 선택)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedButton<int>(
                      segments: [
                        const ButtonSegment(
                          value: 0,
                          icon: Icon(Icons.search),
                          label: Text('지역별 탐색'),
                        ),
                        ButtonSegment(
                          value: 1,
                          icon: const Icon(Icons.favorite),
                          label: Text('내 보관함 (${wishlistSpots.length})'),
                        ),
                      ],
                      selected: {_selectedTab},
                      onSelectionChanged: (newSelection) {
                        final nextTab = newSelection.first;
                        setState(() => _selectedTab = nextTab);
                        _syncMapMarkers(
                          nextTab == 0 ? _searchResults : wishlistSpots,
                        );
                      },
                    ),
                    if (_selectedTab == 0)
                      DropdownButton<String>(
                        value: _selectedAreaCode,
                        items: _areaCodes.entries
                            .map((e) => DropdownMenuItem(
                                  value: e.key,
                                  child: Text(e.value),
                                ))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _selectedAreaCode = value);
                            _fetchTourSpots();
                          }
                        },
                      ),
                    if (_selectedTab == 1)
                      OutlinedButton.icon(
                        onPressed: () => _syncMapMarkers(wishlistSpots),
                        icon: const Icon(Icons.map),
                        label: const Text('보관함 마커 새로고침'),
                      ),
                  ],
                ),
              ),

              // 중단: 카카오지도 영역
              const SizedBox(
                height: 300,
                width: double.infinity,
                child: KakaoMapWidget(),
              ),

              const Divider(height: 1),

              // 하단: 시각화된 관광지 목록 뷰
              Expanded(
                child: _buildListSection(activeSpots, savedIds),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildListSection(List<TourSpot> spots, Set<String> savedIds) {
    if (_selectedTab == 0 && _isLoadingApi) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_selectedTab == 0 && _apiError != null) {
      return Center(child: Text(_apiError!));
    }
    if (spots.isEmpty) {
      return Center(
        child: Text(
          _selectedTab == 0 ? '조회된 관광지가 없습니다.' : '아직 찜한 여행지가 없습니다.',
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: spots.length,
      itemBuilder: (context, index) {
        final spot = spots[index];
        final isSaved = savedIds.contains(spot.contentId);

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            // 카드 클릭 시 카카오지도에서 해당 위치로 이동
            onTap: () {
              _jsFocusKakaoMarker(
                spot.lat.toJS,
                spot.lng.toJS,
                spot.title.toJS,
              );
            },
            child: Row(
              children: [
                // 썸네일 이미지
                SizedBox(
                  width: 120,
                  height: 90,
                  child: spot.imageUrl.isNotEmpty
                      ? Image.network(
                          spot.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const ColoredBox(
                            color: Colors.black12,
                            child: Icon(Icons.image_not_supported),
                          ),
                        )
                      : const ColoredBox(
                          color: Colors.black12,
                          child: Icon(Icons.landscape),
                        ),
                ),
                // 제목 및 주소
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          spot.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          spot.address,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[700],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '위도 ${spot.lat.toStringAsFixed(4)} · 경도 ${spot.lng.toStringAsFixed(4)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // 찜하기 / 취소 버튼
                IconButton(
                  icon: Icon(
                    isSaved ? Icons.favorite : Icons.favorite_border,
                    color: isSaved ? Colors.red : Colors.grey,
                  ),
                  tooltip: isSaved ? '찜 취소' : '보관함에 찜하기',
                  onPressed: () => _toggleWishlist(spot, isSaved),
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        );
      },
    );
  }
}