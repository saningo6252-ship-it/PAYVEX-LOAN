import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PayvexLoanApp());
}

class PayvexLoanApp extends StatelessWidget {
  const PayvexLoanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Payvex Loan',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
          primary: const Color(0xFF0F766E),
          secondary: const Color(0xFF059669),
        ),
        useMaterial3: true,
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
      ),
      home: const RootGateScreen(),
    );
  }
}

// ==================== CONSTANTS & STORAGE ====================
class AdminConfig {
  static const String name = 'Loice Cherotich Marusoi';
  static const List<String> phones = ['0794363801', '0794 363801'];
  static const String pin = '3690';

  static String normalize(String p) => p.replaceAll(RegExp(r'\s+'), '').trim();
  static bool isAdminPhone(String p) =>
      phones.map(normalize).contains(normalize(p));
}

class StorageKeys {
  static const String users = 'payvex_users_v1';
  static const String apps = 'payvex_apps_v1';
  static const String session = 'payvex_session_v1';
  static const String settings = 'payvex_settings_v1';
}

class AppStore {
  static Future<SharedPreferences> _prefs() => SharedPreferences.getInstance();

  static Future<List>> getUsers() async {
    final p = await _prefs();
    final raw = p.getString(StorageKeys.users);
    if (raw == null) return [];
    return List>.from(jsonDecode(raw));
  }

  static Future<void> saveUsers(List> users) async {
    final p = await _prefs();
    await p.setString(StorageKeys.users, jsonEncode(users));
  }

  static Future<List>> getApps() async {
    final p = await _prefs();
    final raw = p.getString(StorageKeys.apps);
    if (raw == null) return [];
    return List>.from(jsonDecode(raw));
  }

  static Future<void> saveApps(List> apps) async {
    final p = await _prefs();
    await p.setString(StorageKeys.apps, jsonEncode(apps));
  }

  static Future> getSettings() async {
    final p = await _prefs();
    final raw = p.getString(StorageKeys.settings);
    if (raw == null) {
      final def = {
        'baseReferralUrl': 'https://payvexloan.app/invite?ref=',
        'customFields': <String>[],
      };
      await p.setString(StorageKeys.settings, jsonEncode(def));
      return def;
    }
    return Map<String, dynamic>.from(jsonDecode(raw));
  }

  static Future<void> saveSettings(Map<String, dynamic> settings) async {
    final p = await _prefs();
    await p.setString(StorageKeys.settings, jsonEncode(settings));
  }

  static Future?> getSession() async {
    final p = await _prefs();
    final raw = p.getString(StorageKeys.session);
    if (raw == null) return null;
    return Map<String, dynamic>.from(jsonDecode(raw));
  }

  static Future<void> setSession(Map<String, dynamic>? session) async {
    final p = await _prefs();
    if (session == null) {
      await p.remove(StorageKeys.session);
    } else {
      await p.setString(StorageKeys.session, jsonEncode(session));
    }
  }
}

// ==================== ROOT GATE ====================
class RootGateScreen extends StatefulWidget {
  const RootGateScreen({super.key});

  @override
  State<RootGateScreen> createState() => _RootGateScreenState();
}

class _RootGateScreenState extends State<RootGateScreen> {
  bool _loading = true;
  Map<String, dynamic>? _session;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  Future<void> _loadSession() async {
    final s = await AppStore.getSession();
    if (!mounted) return;
    setState(() {
      _session = s;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_session == null) {
      return AuthScreen(onAuthSuccess: _loadSession);
    }
    if (_session!['role'] == 'admin') {
      return AdminDashboardScreen(onLogout: () async {
        await AppStore.setSession(null);
        _loadSession();
      });
    }
    return UserDashboardScreen(
      userPhone: _session!['phone'],
      onLogout: () async {
        await AppStore.setSession(null);
        _loadSession();
      },
    );
  }
}

// ==================== 1. AUTH SCREEN ====================
class AuthScreen extends StatefulWidget {
  final VoidCallback onAuthSuccess;
  const AuthScreen({super.key, required this.onAuthSuccess});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Login
  final _loginPhone = TextEditingController();
  final _loginPass = TextEditingController();
  String? _loginError;

  // Register
  final _regName = TextEditingController();
  final _regPhone = TextEditingController();
  final _regPass = TextEditingController();
  final _regRef = TextEditingController();
  String? _regError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loginPhone.dispose();
    _loginPass.dispose();
    _regName.dispose();
    _regPhone.dispose();
    _regPass.dispose();
    _regRef.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    setState(() => _loginError = null);
    final rawPhone = _loginPhone.text.trim();
    final phone = AdminConfig.normalize(rawPhone);
    final pass = _loginPass.text.trim();

    if (phone.isEmpty || pass.isEmpty) {
      setState(() => _loginError = 'Ingiza nambari ya simu na nenosiri/PIN.');
      return;
    }

    // Strict Single Admin Login
    if (AdminConfig.isAdminPhone(rawPhone)) {
      if (pass == AdminConfig.pin) {
        await AppStore.setSession({'role': 'admin', 'phone': phone});
        widget.onAuthSuccess();
      } else {
        setState(() => _loginError = 'PIN ya msimamizi si sahihi.');
      }
      return;
    }

    final users = await AppStore.getUsers();
    final matched = users.cast?>().firstWhere(
          (u) =>
              u != null &&
              AdminConfig.normalize(u['phone'] ?? '') == phone &&
              u['password'] == pass,
          orElse: () => null,
        );

    if (matched == null) {
      setState(() => _loginError = 'Nambari ya simu au nenosiri si sahihi.');
      return;
    }

    await AppStore.setSession({'role': 'user', 'phone': matched['phone']});
    widget.onAuthSuccess();
  }

  Future<void> _handleRegister() async {
    setState(() => _regError = null);
    final name = _regName.text.trim();
    final phone = AdminConfig.normalize(_regPhone.text);
    final pass = _regPass.text.trim();
    String refInput = _regRef.text.trim();

    if (name.isEmpty || phone.isEmpty || pass.length < 4) {
      setState(() => _regError =
          'Jaza jina kamili, simu, na nenosiri (angalau herufi 4).');
      return;
    }

    if (AdminConfig.isAdminPhone(phone)) {
      setState(() => _regError = 'Nambari hii imehifadhiwa.');
      return;
    }

    final users = await AppStore.getUsers();
    final exists =
        users.any((u) => AdminConfig.normalize(u['phone'] ?? '') == phone);
    if (exists) {
      setState(() => _regError = 'Akaunti yenye nambari hii tayari ipo.');
      return;
    }

    if (refInput.contains('ref=')) {
      refInput = refInput.split('ref=').last.split('&').first;
    }

    final last4 =
        phone.length >= 4 ? phone.substring(phone.length - 4) : phone;
    final myRefCode =
        'PVX$last4${DateTime.now().millisecondsSinceEpoch % 1000}';

    final newUser = {
      'fullName': name,
      'phone': phone,
      'password': pass,
      'referredBy': refInput.isEmpty ? null : refInput,
      'myReferralCode': myRefCode,
      'profilePicPath': '',
    };

    users.add(newUser);
    await AppStore.saveUsers(users);
    await AppStore.setSession({'role': 'user', 'phone': phone});
    widget.onAuthSuccess();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F9),
      appBar: AppBar(
        title: const Text('Payvex Loan',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF0F766E),
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TabBar(
                      controller: _tabController,
                      labelColor: const Color(0xFF0F766E),
                      indicatorColor: const Color(0xFF0F766E),
                      tabs: const [
                        Tab(text: 'Ingia (Sign In)'),
                        Tab(text: 'Jisajili (Register)'),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 365,
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          // LOGIN TAB
                          Column(
                            children: [
                              TextField(
                                controller: _loginPhone,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  labelText: 'Nambari ya Simu',
                                  prefixIcon: Icon(Icons.phone),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _loginPass,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  labelText: 'Nenosiri / PIN',
                                  prefixIcon: Icon(Icons.lock),
                                ),
                              ),
                              if (_loginError != null) ...[
                                const SizedBox(height: 8),
                                Text(_loginError!,
                                    style: const TextStyle(
                                        color: Colors.red, fontSize: 12)),
                              ],
                              const SizedBox(height: 18),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: ElevatedButton(
                                  onPressed: _handleLogin,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF0F766E),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(12)),
                                  ),
                                  child: const Text('Ingia',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ],
                          ),

                          // REGISTER TAB
                          SingleChildScrollView(
                            child: Column(
                              children: [
                                TextField(
                                  controller: _regName,
                                  decoration: const InputDecoration(
                                    labelText: 'Jina Kamili',
                                    prefixIcon: Icon(Icons.person),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _regPhone,
                                  keyboardType: TextInputType.phone,
                                  decoration: const InputDecoration(
                                    labelText: 'Nambari ya Simu',
                                    prefixIcon: Icon(Icons.phone),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _regPass,
                                  obscureText: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Nenosiri (Password)',
                                    prefixIcon: Icon(Icons.lock_outline),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _regRef,
                                  decoration: const InputDecoration(
                                    labelText:
                                        'Kiungo au Msimbo wa Rufaa (Hiari)',
                                    prefixIcon: Icon(Icons.card_giftcard),
                                  ),
                                ),
                                if (_regError != null) ...[
                                  const SizedBox(height: 8),
                                  Text(_regError!,
                                      style: const TextStyle(
                                          color: Colors.red, fontSize: 12)),
                                ],
                                const SizedBox(height: 14),
                                SizedBox(
                                  width: double.infinity,
                                  height: 48,
                                  child: ElevatedButton(
                                    onPressed: _handleRegister,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF059669),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                    ),
                                    child: const Text('Fungua Akaunti',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ==================== 2. USER HOME DASHBOARD ====================
class UserDashboardScreen extends StatefulWidget {
  final String userPhone;
  final VoidCallback onLogout;
  const UserDashboardScreen({
    super.key,
    required this.userPhone,
    required this.onLogout,
  });

  @override
  State<UserDashboardScreen> createState() => _UserDashboardScreenState();
}

class _UserDashboardScreenState extends State<UserDashboardScreen> {
  Map<String, dynamic>? _user;
  Map<String, dynamic>? _app;
  Map<String, dynamic>? _settings;
  int _creditLimit = 500;
  int _approvedReferralsCount = 0;

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  Future<void> _refreshData() async {
    final users = await AppStore.getUsers();
    final apps = await AppStore.getApps();
    final settings = await AppStore.getSettings();

    final user = users.firstWhere((u) => u['phone'] == widget.userPhone);
    final myCode = user['myReferralCode'] ?? '';

    final invited = users.where((u) => u['referredBy'] == myCode).toList();
    final approvedRefs = invited.where((inv) {
      final invApp = apps.cast?>().firstWhere(
            (a) => a != null && a['userPhone'] == inv['phone'],
            orElse: () => null,
          );
      return invApp != null && invApp['status'] == 'Approved';
    }).length;

    final userApp = apps.cast?>().firstWhere(
          (a) => a != null && a['userPhone'] == widget.userPhone,
          orElse: () => null,
        );

    if (!mounted) return;
    setState(() {
      _user = user;
      _app = userApp;
      _settings = settings;
      _approvedReferralsCount = approvedRefs;
      _creditLimit = 500 + (approvedRefs * 100);
    });
  }

  Future<void> _changeProfilePic() async {
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked == null) return;

    final users = await AppStore.getUsers();
    final idx = users.indexWhere((u) => u['phone'] == widget.userPhone);
    if (idx != -1) {
      users[idx]['profilePicPath'] = picked.path;
      await AppStore.saveUsers(users);
      _refreshData();
    }
  }

  void _showLegalDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(child: Text(content)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('Funga')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final status =
        _app == null ? 'Unverified' : (_app!['status'] ?? 'Unverified');
    final reason = _app?['adminReason'] ?? '';
    final baseRef = _settings?['baseReferralUrl'] ?? '';
    final myRefLink = '$baseRef${_user!['myReferralCode']}';
    final picPath = _user!['profilePicPath'] ?? '';

    Color badgeColor = Colors.grey.shade300;
    Color badgeText = Colors.black87;
    if (status == 'Waiting for approval') {
      badgeColor = Colors.amber.shade200;
      badgeText = Colors.amber.shade900;
    } else if (status == 'Approved') {
      badgeColor = Colors.green.shade200;
      badgeText = Colors.green.shade900;
    } else if (status == 'Rejected' || status == 'Resubmit Required') {
      badgeColor = Colors.red.shade200;
      badgeText = Colors.red.shade900;
    }

    final needsResubmit =
        status == 'Rejected' || status == 'Resubmit Required';

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F9),
      appBar: AppBar(
        title: const Text('Payvex Loan',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF0F766E),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Profile & Credit Banner
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF134E4A), Color(0xFF0F766E)],
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _changeProfilePic,
                        child: Stack(
                          children: [
                            CircleAvatar(
                              radius: 34,
                              backgroundColor: Colors.green,
                              backgroundImage: (picPath.isNotEmpty &&
                                      File(picPath).existsSync())
                                  ? FileImage(File(picPath))
                                  : null,
                              child: (picPath.isEmpty ||
                                      !File(picPath).existsSync())
                                  ? Text(
                                      (_user!['fullName'] ?? 'U')[0]
                                          .toUpperCase(),
                                      style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white),
                                    )
                                  : null,
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.camera_alt,
                                    size: 14, color: Color(0xFF0F766E)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _user!['fullName'] ?? '',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold),
                            ),
                            Text(
                              _user!['phone'] ?? '',
                              style: const TextStyle(
                                  color: Colors.tealAccent, fontSize: 12),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: badgeColor,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                status,
                                style: TextStyle(
                                    color: badgeText,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(color: Colors.white24, height: 24),
                  const Text('Kikomo cha Mkopo (Credit Limit)',
                      style: TextStyle(color: Colors.white70, fontSize: 12)),
                  Text(
                    '\$$_creditLimit',
                    style: const TextStyle(
                        color: Color(0xFF34D399),
                        fontSize: 30,
                        fontWeight: FontWeight.w900),
                  ),
                  Text(
                    'Msingi \$500 + \$100 kwa rufaa zilizoidhinishwa ($_approvedReferralsCount)',
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),

            // Admin Reason / Resubmit Box
            if (needsResubmit ||
                (status == 'Approved' && reason.toString().isNotEmpty)) ...[
              const SizedBox(height: 14),
              Card(
                color: needsResubmit ? Colors.red.shade50 : Colors.green.shade50,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                      color: needsResubmit ? Colors.red : Colors.green),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        needsResubmit
                            ? 'Ujumbe wa Msimamizi ($status)'
                            : 'Maelezo ya Idhini',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: needsResubmit
                                ? Colors.red.shade900
                                : Colors.green.shade900),
                      ),
                      const SizedBox(height: 4),
                      Text(reason.toString().isEmpty
                          ? 'Tafadhali kagua taarifa zako na picha ili zilingane na kitambulisho/benki.'
                          : reason),
                      if (needsResubmit) ...[
                        const SizedBox(height: 10),
                        ElevatedButton.icon(
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => FiveStepLoanFormScreen(
                                  user: _user!,
                                  maxLimit: _creditLimit,
                                  existingApp: _app,
                                  isResubmit: true,
                                ),
                              ),
                            );
                            _refreshData();
                          },
                          icon: const Icon(Icons.refresh),
                          label: const Text('Resubmit & Edit Application'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.amber.shade800,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 16),

            // Loan Application Card
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Ombi la Mkopo',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    if (_app != null) ...[
                      Text(
                          'Kiasi: \$${_app!['loanAmount']} | Muda: ${_app!['duration']} siku'),
                      Text(
                          'Benki: ${_app!['bankName']} (${_app!['bankAccount']})'),
                      const SizedBox(height: 10),
                    ] else
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: Text(
                            'Kamilisha hatua 5 za maombi ili kuomba mkopo hadi \$$_creditLimit.'),
                      ),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        onPressed: (status == 'Unverified' || needsResubmit)
                            ? () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => FiveStepLoanFormScreen(
                                      user: _user!,
                                      maxLimit: _creditLimit,
                                      existingApp: _app,
                                      isResubmit: needsResubmit,
                                    ),
                                  ),
                                );
                                _refreshData();
                              }
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F766E),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(
                          _app == null
                              ? 'Anza Maombi ya Mkopo'
                              : (needsResubmit
                                  ? 'Tuma Tena Ombi (Resubmit)'
                                  : 'Hali ya Ombi: $status'),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Referral Link Card
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Kiungo Chako cha Rufaa',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    const Text(
                        'Alika marafiki; kila rufaa iliyoidhinishwa huongeza \$100 kwenye kikomo chako.',
                        style: TextStyle(fontSize: 12, color: Colors.black54)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Text(myRefLink,
                                style: const TextStyle(fontSize: 12)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: myRefLink));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Kiungo kimenakiliwa!')),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 16),
                          label: const Text('Copy'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F766E),
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: () => _showLegalDialog(
                    'Privacy Policy',
                    'Payvex Loan hukusanya taarifa binafsi, maelezo ya benki, na picha za kitambulisho kwa ajili ya uhakiki wa mkopo na usalama pekee.',
                  ),
                  child: const Text('Privacy Policy'),
                ),
                const Text('•'),
                TextButton(
                  onPressed: () => _showLegalDialog(
                    'Terms & Conditions',
                    'Mwombaji lazima atoe kitambulisho halali na akaunti ya benki inayolingana. Kikomo huanza \$500 na huongezeka \$100 kwa kila rufaa iliyoidhinishwa. Muda wa malipo ni siku 14, 30, au 60.',
                  ),
                  child: const Text('Terms & Conditions'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== 3. 5-STEP LOAN APPLICATION FORM ====================
class FiveStepLoanFormScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final int maxLimit;
  final Map<String, dynamic>? existingApp;
  final bool isResubmit;

  const FiveStepLoanFormScreen({
    super.key,
    required this.user,
    required this.maxLimit,
    this.existingApp,
    required this.isResubmit,
  });

  @override
  State<FiveStepLoanFormScreen> createState() => _FiveStepLoanFormScreenState();
}

class _FiveStepLoanFormScreenState extends State<FiveStepLoanFormScreen> {
  int _step = 0;
  List<String> _customFieldLabels = [];
  final Map<String, TextEditingController> _customControllers = {};

  // Step 1
  late final TextEditingController _fullName;
  late final TextEditingController _dob;
  String _gender = 'Male';
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _country;
  late final TextEditingController _city;
  late final TextEditingController _postal;

  // Step 2
  String _employment = 'Employed Full-Time';
  late final TextEditingController _income;
  late final TextEditingController _emergName;
  late final TextEditingController _emergPhone;
  late final TextEditingController _emergRel;

  // Step 3
  late final TextEditingController _amount;
  int _duration = 30;
  late final TextEditingController _purpose;
  late final TextEditingController _bankName;
  late final TextEditingController _bankAccount;

  // Step 4
  String _idType = 'National ID';
  String _idFrontPath = '';
  String _idBackPath = '';
  String _selfiePath = '';

  // Step 5
  late final TextEditingController _pin;
  bool _acceptedTerms = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existingApp;
    _fullName = TextEditingController(
        text: e?['fullName'] ?? widget.user['fullName'] ?? '');
    _dob = TextEditingController(text: e?['dob'] ?? '');
    _gender = e?['gender'] ?? 'Male';
    _phone =
        TextEditingController(text: e?['phone'] ?? widget.user['phone'] ?? '');
    _email = TextEditingController(text: e?['email'] ?? '');
    _country = TextEditingController(text: e?['country'] ?? 'Kenya');
    _city = TextEditingController(text: e?['city'] ?? '');
    _postal = TextEditingController(text: e?['postal'] ?? '');

    _employment = e?['employment'] ?? 'Employed Full-Time';
    _income = TextEditingController(text: '${e?['income'] ?? ''}');
    _emergName = TextEditingController(text: e?['emergName'] ?? '');
    _emergPhone = TextEditingController(text: e?['emergPhone'] ?? '');
    _emergRel = TextEditingController(text: e?['emergRel'] ?? '');

    _amount = TextEditingController(text: '${e?['loanAmount'] ?? ''}');
    _duration = e?['duration'] ?? 30;
    _purpose = TextEditingController(text: e?['purpose'] ?? '');
    _bankName = TextEditingController(text: e?['bankName'] ?? '');
    _bankAccount = TextEditingController(text: e?['bankAccount'] ?? '');

    _idType = e?['idType'] ?? 'National ID';
    _idFrontPath = e?['idFrontPath'] ?? '';
    _idBackPath = e?['idBackPath'] ?? '';
    _selfiePath = e?['selfiePath'] ?? '';

    _pin = TextEditingController(text: e?['pin'] ?? '');
    _loadCustomFields();
  }

  Future<void> _loadCustomFields() async {
    final settings = await AppStore.getSettings();
    final labels = List<String>.from(settings['customFields'] ?? []);
    final savedAnswers =
        Map<String, dynamic>.from(widget.existingApp?['customAnswers'] ?? {});
    for (final lbl in labels) {
      _customControllers[lbl] =
          TextEditingController(text: '${savedAnswers[lbl] ?? ''}');
    }
    if (!mounted) return;
    setState(() => _customFieldLabels = labels);
  }

  Future<void> _pickKycPhoto(String target) async {
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked == null) return;
    setState(() {
      if (target == 'front') _idFrontPath = picked.path;
      if (target == 'back') _idBackPath = picked.path;
      if (target == 'selfie') _selfiePath = picked.path;
    });
  }

  void _nextStep() {
    if (_step == 0) {
      if (_fullName.text.trim().isEmpty ||
          _dob.text.trim().isEmpty ||
          _phone.text.trim().isEmpty ||
          _email.text.trim().isEmpty ||
          _city.text.trim().isEmpty) {
        _toast('Kamilisha sehemu zote za Hatua ya 1.');
        return;
      }
    } else if (_step == 1) {
      if (_income.text.trim().isEmpty ||
          _emergName.text.trim().isEmpty ||
          _emergPhone.text.trim().isEmpty ||
          _emergRel.text.trim().isEmpty) {
        _toast('Kamilisha sehemu zote za Hatua ya 2.');
        return;
      }
    } else if (_step == 2) {
      final amt = double.tryParse(_amount.text.trim()) ?? 0;
      if (amt <= 0 ||
          amt > widget.maxLimit ||
          _purpose.text.trim().isEmpty ||
          _bankName.text.trim().isEmpty ||
          _bankAccount.text.trim().isEmpty) {
        _toast(
            'Weka kiasi halali (hadi \$${widget.maxLimit}), madhumuni, benki na akaunti.');
        return;
      }
    } else if (_step == 3) {
      if (_idFrontPath.isEmpty ||
          _idBackPath.isEmpty ||
          _selfiePath.isEmpty) {
        _toast('Pakia picha zote 3: ID Front, ID Back, na Selfie.');
        return;
      }
    }
    setState(() => _step++);
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _submit() async {
    final pinVal = _pin.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(pinVal)) {
      _toast('PIN lazima iwe tarakimu 4.');
      return;
    }
    if (!_acceptedTerms) {
      _toast('Kubali sheria na masharti kwanza.');
      return;
    }

    final customAnswers = <String, String>{};
    for (final lbl in _customFieldLabels) {
      customAnswers[lbl] = _customControllers[lbl]?.text.trim() ?? '';
    }

    final appData = {
      'userPhone': widget.user['phone'],
      'fullName': _fullName.text.trim(),
      'dob': _dob.text.trim(),
      'gender': _gender,
      'phone': _phone.text.trim(),
      'email': _email.text.trim(),
      'country': _country.text.trim(),
      'city': _city.text.trim(),
      'postal': _postal.text.trim(),
      'employment': _employment,
      'income': _income.text.trim(),
      'emergName': _emergName.text.trim(),
      'emergPhone': _emergPhone.text.trim(),
      'emergRel': _emergRel.text.trim(),
      'loanAmount': _amount.text.trim(),
      'duration': _duration,
      'purpose': _purpose.text.trim(),
      'bankName': _bankName.text.trim(),
      'bankAccount': _bankAccount.text.trim(),
      'idType': _idType,
      'idFrontPath': _idFrontPath,
      'idBackPath': _idBackPath,
      'selfiePath': _selfiePath,
      'pin': pinVal,
      'customAnswers': customAnswers,
      'status': 'Waiting for approval',
      'adminReason': '',
      'submittedAt': DateTime.now().toString().substring(0, 16),
    };

    final apps = await AppStore.getApps();
    final idx = apps.indexWhere((a) => a['userPhone'] == widget.user['phone']);
    if (idx != -1) {
      apps[idx] = appData;
    } else {
      apps.add(appData);
    }
    await AppStore.saveApps(apps);

    if (!mounted) return;
    _toast('Ombi limetumwa! Hali: Waiting for approval.');
    Navigator.pop(context);
  }

  Widget _photoTile(String label, String path, VoidCallback onTap) {
    final exists = path.isNotEmpty && File(path).existsSync();
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 110,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.teal.shade300),
        ),
        child: exists
            ? ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(File(path), fit: BoxFit.cover),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.upload_file, color: Color(0xFF0F766E)),
                  const SizedBox(height: 4),
                  Text(label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.bold)),
                ],
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stepTitles = [
      'Hatua 1: Binafsi & Mawasiliano',
      'Hatua 2: Kazi/Biashara & Dharura',
      'Hatua 3: Mkopo & Benki',
      'Hatua 4: Utambulisho & Picha',
      'Hatua 5: PIN & Uthibitisho',
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isResubmit
            ? 'Resubmit Ombi (Hatua ${_step + 1}/5)'
            : 'Fomu ya Mkopo (Hatua ${_step + 1}/5)'),
        backgroundColor: const Color(0xFF0F766E),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          LinearProgressIndicator(value: (_step + 1) / 5),
          const SizedBox(height: 12),
          Text(stepTitles[_step],
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),
          if (_step == 0) ...[
            TextField(
                controller: _fullName,
                decoration: const InputDecoration(labelText: 'Jina Kamili *')),
            const SizedBox(height: 10),
            TextField(
                controller: _dob,
                decoration: const InputDecoration(
                    labelText: 'Tarehe ya Kuzaliwa (YYYY-MM-DD) *')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _gender,
              decoration: const InputDecoration(labelText: 'Jinsia *'),
              items: const [
                DropdownMenuItem(value: 'Male', child: Text('Male')),
                DropdownMenuItem(value: 'Female', child: Text('Female')),
                DropdownMenuItem(value: 'Other', child: Text('Other')),
              ],
              onChanged: (v) => setState(() => _gender = v ?? 'Male'),
            ),
            const SizedBox(height: 10),
            TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Simu *')),
            const SizedBox(height: 10),
            TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Barua Pepe *')),
            const SizedBox(height: 10),
            TextField(
                controller: _country,
                decoration: const InputDecoration(labelText: 'Nchi *')),
            const SizedBox(height: 10),
            TextField(
                controller: _city,
                decoration: const InputDecoration(labelText: 'Mji *')),
            const SizedBox(height: 10),
            TextField(
                controller: _postal,
                decoration: const InputDecoration(labelText: 'Msimbo wa Posta')),
          ] else if (_step == 1) ...[
            DropdownButtonFormField<String>(
              value: _employment,
              decoration:
                  const InputDecoration(labelText: 'Hali ya Ajira / Biashara *'),
              items: const [
                DropdownMenuItem(
                    value: 'Employed Full-Time',
                    child: Text('Employed Full-Time')),
                DropdownMenuItem(
                    value: 'Self-Employed / Business',
                    child: Text('Self-Employed / Business')),
                DropdownMenuItem(value: 'Freelance', child: Text('Freelance')),
              ],
              onChanged: (v) =>
                  setState(() => _employment = v ?? 'Employed Full-Time'),
            ),
            const SizedBox(height: 10),
            TextField(
                controller: _income,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Kipato cha Kila Mwezi (\$) *')),
            const SizedBox(height: 10),
            TextField(
                controller: _emergName,
                decoration: const InputDecoration(
                    labelText: 'Jina la Mtu wa Dharura *')),
            const SizedBox(height: 10),
            TextField(
                controller: _emergPhone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                    labelText: 'Simu ya Mtu wa Dharura *')),
            const SizedBox(height: 10),
            TextField(
                controller: _emergRel,
                decoration: const InputDecoration(
                    labelText: 'Uhusiano na Mtu wa Dharura *')),
          ] else if (_step == 2) ...[
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                  labelText: 'Kiasi cha Mkopo (\$ Max: ${widget.maxLimit}) *'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              value: _duration,
              decoration:
                  const InputDecoration(labelText: 'Muda wa Mkopo (Siku) *'),
              items: const [
                DropdownMenuItem(value: 14, child: Text('Siku 14')),
                DropdownMenuItem(value: 30, child: Text('Siku 30')),
                DropdownMenuItem(value: 60, child: Text('Siku 60')),
              ],
              onChanged: (v) => setState(() => _duration = v ?? 30),
            ),
            const SizedBox(height: 10),
            TextField(
                controller: _purpose,
                decoration:
                    const InputDecoration(labelText: 'Madhumuni ya Mkopo *')),
            const SizedBox(height: 10),
            TextField(
                controller: _bankName,
                decoration:
                    const InputDecoration(labelText: 'Jina la Benki *')),
            const SizedBox(height: 10),
            TextField(
                controller: _bankAccount,
                decoration: const InputDecoration(
                    labelText: 'Nambari ya Akaunti ya Benki *')),
          ] else if (_step == 3) ...[
            DropdownButtonFormField<String>(
              value: _idType,
              decoration:
                  const InputDecoration(labelText: 'Aina ya Kitambulisho *'),
              items: const [
                DropdownMenuItem(
                    value: 'National ID', child: Text('National ID')),
                DropdownMenuItem(value: 'Passport', child: Text('Passport')),
                DropdownMenuItem(
                    value: 'Driver License', child: Text('Driver License')),
              ],
              onChanged: (v) => setState(() => _idType = v ?? 'National ID'),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                    child: _photoTile('ID Front', _idFrontPath,
                        () => _pickKycPhoto('front'))),
                const SizedBox(width: 8),
                Expanded(
                    child: _photoTile(
                        'ID Back', _idBackPath, () => _pickKycPhoto('back'))),
                const SizedBox(width: 8),
                Expanded(
                    child: _photoTile(
                        'Selfie', _selfiePath, () => _pickKycPhoto('selfie'))),
              ],
            ),
          ] else if (_step == 4) ...[
            TextField(
              controller: _pin,
              keyboardType: TextInputType.number,
              maxLength: 4,
              obscureText: true,
              decoration: const InputDecoration(
                  labelText: 'Nambari ya Siri (PIN ya Tarakimu 4) *'),
            ),
            ..._customFieldLabels.map((lbl) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: _customControllers[lbl],
                    decoration: InputDecoration(labelText: '$lbl *'),
                  ),
                )),
            CheckboxListTile(
              value: _acceptedTerms,
              onChanged: (v) => setState(() => _acceptedTerms = v ?? false),
              title: const Text(
                'Ninakubali sheria na masharti na uthibitisho wa taarifa zangu.',
                style: TextStyle(fontSize: 12),
              ),
              controlAffinity: ListTileControlAffinity.leading,
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              if (_step > 0)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _step--),
                    child: const Text('Nyuma'),
                  ),
                ),
              if (_step > 0) const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _step < 4 ? _nextStep : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(_step < 4 ? 'Endelea' : 'Wasilisha Ombi'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ==================== 4. ADMIN DASHBOARD ====================
class AdminDashboardScreen extends StatefulWidget {
  final VoidCallback onLogout;
  const AdminDashboardScreen({super.key, required this.onLogout});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  List> _apps = [];
  List> _users = [];
  final TextEditingController _baseRefController = TextEditingController();
  final TextEditingController _newFieldController = TextEditingController();
  List<String> _customFields = [];

  @override
  void initState() {
    super.initState();
    _loadAdminData();
  }

  Future<void> _loadAdminData() async {
    final apps = await AppStore.getApps();
    final users = await AppStore.getUsers();
    final settings = await AppStore.getSettings();
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _users = users;
      _baseRefController.text = settings['baseReferralUrl'] ?? '';
      _customFields = List<String>.from(settings['customFields'] ?? []);
    });
  }

  Future<void> _saveBaseRef() async {
    final s = await AppStore.getSettings();
    s['baseReferralUrl'] = _baseRefController.text.trim();
    await AppStore.saveSettings(s);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kiungo kikuu cha rufaa kimehifadhiwa.')));
  }

  Future<void> _addCustomField() async {
    final txt = _newFieldController.text.trim();
    if (txt.isEmpty) return;
    _customFields.add(txt);
    final s = await AppStore.getSettings();
    s['customFields'] = _customFields;
    await AppStore.saveSettings(s);
    _newFieldController.clear();
    setState(() {});
  }

  Future<void> _removeCustomField(int idx) async {
    _customFields.removeAt(idx);
    final s = await AppStore.getSettings();
    s['customFields'] = _customFields;
    await AppStore.saveSettings(s);
    setState(() {});
  }

  Future<void> _updateAppDecision(
      int index, String status, String reason) async {
    _apps[index]['status'] = status;
    _apps[index]['adminReason'] = reason;
    await AppStore.saveApps(_apps);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Hali imebadilishwa kuwa: $status')),
    );
    setState(() {});
  }

  Widget _adminImg(String path, String label) {
    final exists = path.isNotEmpty && File(path).existsSync();
    return Column(
      children: [
        Text(label,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Container(
          height: 85,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(8),
          ),
          child: exists
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(File(path), fit: BoxFit.cover),
                )
              : const Center(
                  child: Text('No Image', style: TextStyle(fontSize: 10))),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F9),
      appBar: AppBar(
        title: const Text('Admin — ${AdminConfig.name}',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        actions: [
          IconButton(onPressed: widget.onLogout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Master Referral URL
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Kiungo Kikuu cha Rufaa',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _baseRefController,
                          decoration: const InputDecoration(
                              isDense: true, labelText: 'Base Referral URL'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _saveBaseRef,
                        child: const Text('Hifadhi'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Custom Extra Form Fields
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Vipengele vya Ziada vya Fomu (Hatua 5)',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _newFieldController,
                          decoration: const InputDecoration(
                              isDense: true,
                              labelText: 'Swali / Kipengele kipya'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _addCustomField,
                        child: const Text('+ Ongeza'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...List.generate(
                    _customFields.length,
                    (i) => ListTile(
                      dense: true,
                      title: Text(_customFields[i]),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _removeCustomField(i),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),
          Text('Maombi Yote (${_apps.length})',
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),

          ...List.generate(_apps.length, (idx) {
            final a = _apps[idx];
            final userObj = _users.cast?>().firstWhere(
                  (u) => u != null && u['phone'] == a['userPhone'],
                  orElse: () => null,
                );
            final profilePath = userObj?['profilePicPath'] ?? '';
            String selectedStatus = a['status'] ?? 'Waiting for approval';
            final reasonCtrl =
                TextEditingController(text: a['adminReason'] ?? '');

            final customMap =
                Map<String, dynamic>.from(a['customAnswers'] ?? {});

            return StatefulBuilder(builder: (ctx, setCardState) {
              return Card(
                margin: const EdgeInsets.only(bottom: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundImage: (profilePath.isNotEmpty &&
                                    File(profilePath).existsSync())
                                ? FileImage(File(profilePath))
                                : null,
                            child: (profilePath.isEmpty ||
                                    !File(profilePath).existsSync())
                                ? const Icon(Icons.person)
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(a['fullName'] ?? '',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15)),
                                Text('${a['phone']} • ${a['email']}',
                                    style: const TextStyle(fontSize: 12)),
                              ],
                            ),
                          ),
                          Chip(label: Text(a['status'] ?? '')),
                        ],
                      ),
                      const Divider(),
                      Text(
                          'DOB: ${a['dob']} (${a['gender']}) • ${a['city']}, ${a['country']} (${a['postal']})'),
                      Text(
                          'Kazi: ${a['employment']} • Kipato: \$${a['income']}'),
                      Text(
                          'Dharura: ${a['emergName']} (${a['emergRel']}) - ${a['emergPhone']}'),
                      Text(
                          'Mkopo: \$${a['loanAmount']} (${a['duration']} days) • ${a['purpose']}'),
                      Text(
                          'Benki: ${a['bankName']} • Akaunti: ${a['bankAccount']}'),
                      Text('PIN ya Mwombaji: ${a['pin']} • ID: ${a['idType']}'),
                      if (customMap.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        ...customMap.entries.map((e) => Text(
                            '${e.key}: ${e.value}',
                            style: const TextStyle(fontWeight: FontWeight.w600))),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                              child:
                                  _adminImg(a['idFrontPath'] ?? '', 'ID Front')),
                          const SizedBox(width: 8),
                          Expanded(
                              child:
                                  _adminImg(a['idBackPath'] ?? '', 'ID Back')),
                          const SizedBox(width: 8),
                          Expanded(
                              child:
                                  _adminImg(a['selfiePath'] ?? '', 'Selfie')),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: selectedStatus,
                        decoration: const InputDecoration(
                            isDense: true, labelText: 'Weka Hali'),
                        items: const [
                          DropdownMenuItem(
                              value: 'Waiting for approval',
                              child: Text('Waiting for approval')),
                          DropdownMenuItem(
                              value: 'Approved', child: Text('Approved')),
                          DropdownMenuItem(
                              value: 'Resubmit Required',
                              child: Text('Resubmit Required')),
                          DropdownMenuItem(
                              value: 'Rejected', child: Text('Rejected')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setCardState(() => selectedStatus = v);
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: reasonCtrl,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText:
                              'Sababu / Maelezo (mf. tofauti ya kitambulisho/benki)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => _updateAppDecision(
                              idx, selectedStatus, reasonCtrl.text.trim()),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F766E),
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Hifadhi Uamuzi'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            });
          }),
        ],
      ),
    );
  }
}
