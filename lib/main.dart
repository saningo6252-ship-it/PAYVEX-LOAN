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

const String kAdminName = 'Loice Cherotich Marusoi';
const List<String> kAdminPhones = ['0794363801', '0794 363801'];
const String kAdminPin = '3690';

String cleanPhone(String input) {
  return input.replaceAll(RegExp(r'\s+'), '').trim();
}

bool isAdminPhone(String input) {
  final target = cleanPhone(input);
  for (final p in kAdminPhones) {
    if (cleanPhone(p) == target) return true;
  }
  return false;
}

Future<List>> loadUsersList() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString('payvex_users_v1');
  if (raw == null || raw.isEmpty) return [];
  final list = jsonDecode(raw) as List<dynamic>;
  final out = >[];
  for (final item in list) {
    if (item is Map) out.add(Map<String, dynamic>.from(item));
  }
  return out;
}

Future<void> saveUsersList(List> users) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('payvex_users_v1', jsonEncode(users));
}

Future<List>> loadAppsList() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString('payvex_apps_v1');
  if (raw == null || raw.isEmpty) return [];
  final list = jsonDecode(raw) as List<dynamic>;
  final out = >[];
  for (final item in list) {
    if (item is Map) out.add(Map<String, dynamic>.from(item));
  }
  return out;
}

Future<void> saveAppsList(List> apps) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('payvex_apps_v1', jsonEncode(apps));
}

Future> loadAppSettings() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString('payvex_settings_v1');
  if (raw == null || raw.isEmpty) {
    final defaults = <String, dynamic>{
      'baseReferralUrl': 'https://payvexloan.app/invite?ref=',
      'customFields': <String>[],
    };
    await prefs.setString('payvex_settings_v1', jsonEncode(defaults));
    return defaults;
  }
  final decoded = jsonDecode(raw);
  if (decoded is Map) {
    return Map<String, dynamic>.from(decoded);
  }
  return <String, dynamic>{
    'baseReferralUrl': 'https://payvexloan.app/invite?ref=',
    'customFields': <String>[],
  };
}

Future<void> saveAppSettings(Map<String, dynamic> settings) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('payvex_settings_v1', jsonEncode(settings));
}

Future?> loadSessionData() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString('payvex_session_v1');
  if (raw == null || raw.isEmpty) return null;
  final decoded = jsonDecode(raw);
  if (decoded is Map) return Map<String, dynamic>.from(decoded);
  return null;
}

Future<void> writeSessionData(Map<String, dynamic>? session) async {
  final prefs = await SharedPreferences.getInstance();
  if (session == null) {
    await prefs.remove('payvex_session_v1');
  } else {
    await prefs.setString('payvex_session_v1', jsonEncode(session));
  }
}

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
    _initSession();
  }

  Future<void> _initSession() async {
    final s = await loadSessionData();
    setState(() {
      _session = s;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_session == null) {
      return AuthScreen(onSuccess: _initSession);
    }
    if (_session!['role'] == 'admin') {
      return AdminDashboardScreen(
        onLogout: () async {
          await writeSessionData(null);
          await _initSession();
        },
      );
    }
    return UserDashboardScreen(
      userPhone: (_session!['phone'] ?? '').toString(),
      onLogout: () async {
        await writeSessionData(null);
        await _initSession();
      },
    );
  }
}

class AuthScreen extends StatefulWidget {
  final Future<void> Function() onSuccess;
  const AuthScreen({super.key, required this.onSuccess});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  final _loginPhone = TextEditingController();
  final _loginPass = TextEditingController();
  String? _loginErr;

  final _regName = TextEditingController();
  final _regPhone = TextEditingController();
  final _regPass = TextEditingController();
  final _regRef = TextEditingController();
  String? _regErr;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _loginPhone.dispose();
    _loginPass.dispose();
    _regName.dispose();
    _regPhone.dispose();
    _regPass.dispose();
    _regRef.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    setState(() => _loginErr = null);
    final raw = _loginPhone.text.trim();
    final ph = cleanPhone(raw);
    final pw = _loginPass.text.trim();
    if (ph.isEmpty || pw.isEmpty) {
      setState(() => _loginErr = 'Ingiza nambari ya simu na nenosiri/PIN.');
      return;
    }
    if (isAdminPhone(raw)) {
      if (pw == kAdminPin) {
        await writeSessionData({'role': 'admin', 'phone': ph});
        await widget.onSuccess();
      } else {
        setState(() => _loginErr = 'PIN ya msimamizi si sahihi.');
      }
      return;
    }
    final users = await loadUsersList();
    Map<String, dynamic>? found;
    for (final u in users) {
      if (cleanPhone((u['phone'] ?? '').toString()) == ph &&
          (u['password'] ?? '').toString() == pw) {
        found = u;
        break;
      }
    }
    if (found == null) {
      setState(() => _loginErr = 'Nambari ya simu au nenosiri si sahihi.');
      return;
    }
    await writeSessionData({'role': 'user', 'phone': found['phone']});
    await widget.onSuccess();
  }

  Future<void> _register() async {
    setState(() => _regErr = null);
    final name = _regName.text.trim();
    final ph = cleanPhone(_regPhone.text);
    final pw = _regPass.text.trim();
    String refCode = _regRef.text.trim();
    if (name.isEmpty || ph.isEmpty || pw.length < 4) {
      setState(() => _regErr =
          'Jaza jina kamili, simu, na nenosiri (angalau herufi 4).');
      return;
    }
    if (isAdminPhone(ph)) {
      setState(() => _regErr = 'Nambari hii imehifadhiwa.');
      return;
    }
    final users = await loadUsersList();
    for (final u in users) {
      if (cleanPhone((u['phone'] ?? '').toString()) == ph) {
        setState(() => _regErr = 'Akaunti yenye nambari hii tayari ipo.');
        return;
      }
    }
    if (refCode.contains('ref=')) {
      refCode = refCode.split('ref=').last.split('&').first;
    }
    final suffix = ph.length >= 4 ? ph.substring(ph.length - 4) : ph;
    final code = 'PVX$suffix${DateTime.now().millisecondsSinceEpoch % 1000}';
    users.add(<String, dynamic>{
      'fullName': name,
      'phone': ph,
      'password': pw,
      'referredBy': refCode.isEmpty ? null : refCode,
      'myReferralCode': code,
      'profilePicPath': '',
    });
    await saveUsersList(users);
    await writeSessionData({'role': 'user', 'phone': ph});
    await widget.onSuccess();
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
                      controller: _tabs,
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
                        controller: _tabs,
                        children: [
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
                              if (_loginErr != null) ...[
                                const SizedBox(height: 8),
                                Text(_loginErr!,
                                    style: const TextStyle(
                                        color: Colors.red, fontSize: 12)),
                              ],
                              const SizedBox(height: 18),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: ElevatedButton(
                                  onPressed: _login,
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
                                if (_regErr != null) ...[
                                  const SizedBox(height: 8),
                                  Text(_regErr!,
                                      style: const TextStyle(
                                          color: Colors.red, fontSize: 12)),
                                ],
                                const SizedBox(height: 14),
                                SizedBox(
                                  width: double.infinity,
                                  height: 48,
                                  child: ElevatedButton(
                                    onPressed: _register,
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

class UserDashboardScreen extends StatefulWidget {
  final String userPhone;
  final Future<void> Function() onLogout;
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
  int _limit = 500;
  int _approvedRefs = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final users = await loadUsersList();
    final apps = await loadAppsList();
    final settings = await loadAppSettings();

    Map<String, dynamic>? me;
    for (final u in users) {
      if ((u['phone'] ?? '').toString() == widget.userPhone) {
        me = u;
        break;
      }
    }
    if (me == null) return;

    final myCode = (me['myReferralCode'] ?? '').toString();
    int approvedCount = 0;
    for (final u in users) {
      if ((u['referredBy'] ?? '').toString() == myCode) {
        final invPhone = (u['phone'] ?? '').toString();
        for (final a in apps) {
          if ((a['userPhone'] ?? '').toString() == invPhone &&
              (a['status'] ?? '').toString() == 'Approved') {
            approvedCount++;
            break;
          }
        }
      }
    }

    Map<String, dynamic>? myApp;
    for (final a in apps) {
      if ((a['userPhone'] ?? '').toString() == widget.userPhone) {
        myApp = a;
        break;
      }
    }

    setState(() {
      _user = me;
      _app = myApp;
      _settings = settings;
      _approvedRefs = approvedCount;
      _limit = 500 + (approvedCount * 100);
    });
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked == null) return;
    final users = await loadUsersList();
    for (int i = 0; i < users.length; i++) {
      if ((users[i]['phone'] ?? '').toString() == widget.userPhone) {
        users[i]['profilePicPath'] = picked.path;
        break;
      }
    }
    await saveUsersList(users);
    await _refresh();
  }

  void _openInfoDialog(String title, String body) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Funga'),
          ),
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
        _app == null ? 'Unverified' : (_app!['status'] ?? 'Unverified').toString();
    final reason = (_app?['adminReason'] ?? '').toString();
    final baseUrl = (_settings?['baseReferralUrl'] ?? '').toString();
    final refLink = '$baseUrl${_user!['myReferralCode'] ?? ''}';
    final picPath = (_user!['profilePicPath'] ?? '').toString();
    final fullName = (_user!['fullName'] ?? 'User').toString();

    Color badgeBg = Colors.grey.shade300;
    Color badgeFg = Colors.black87;
    if (status == 'Waiting for approval') {
      badgeBg = Colors.amber.shade200;
      badgeFg = Colors.amber.shade900;
    } else if (status == 'Approved') {
      badgeBg = Colors.green.shade200;
      badgeFg = Colors.green.shade900;
    } else if (status == 'Rejected' || status == 'Resubmit Required') {
      badgeBg = Colors.red.shade200;
      badgeFg = Colors.red.shade900;
    }

    final canResubmit = status == 'Rejected' || status == 'Resubmit Required';

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F9),
      appBar: AppBar(
        title: const Text('Payvex Loan',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF0F766E),
        foregroundColor: Colors.white,
        actions: [
          IconButton(onPressed: widget.onLogout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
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
                        onTap: _pickAvatar,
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
                                      fullName.isNotEmpty
                                          ? fullName[0].toUpperCase()
                                          : 'U',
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
                              fullName,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold),
                            ),
                            Text(
                              (_user!['phone'] ?? '').toString(),
                              style: const TextStyle(
                                  color: Colors.tealAccent, fontSize: 12),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: badgeBg,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                status,
                                style: TextStyle(
                                    color: badgeFg,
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
                  const Text('Kikomo cha Mkopo',
                      style: TextStyle(color: Colors.white70, fontSize: 12)),
                  Text(
                    '\$$_limit',
                    style: const TextStyle(
                        color: Color(0xFF34D399),
                        fontSize: 30,
                        fontWeight: FontWeight.w900),
                  ),
                  Text(
                    'Msingi \$500 + \$100 kwa rufaa zilizoidhinishwa ($_approvedRefs)',
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
            if (canResubmit || (status == 'Approved' && reason.isNotEmpty)) ...[
              const SizedBox(height: 14),
              Card(
                color: canResubmit ? Colors.red.shade50 : Colors.green.shade50,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: canResubmit ? Colors.red : Colors.green),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        canResubmit
                            ? 'Ujumbe wa Msimamizi ($status)'
                            : 'Maelezo ya Idhini',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: canResubmit
                                ? Colors.red.shade900
                                : Colors.green.shade900),
                      ),
                      const SizedBox(height: 4),
                      Text(reason.isEmpty
                          ? 'Kagua taarifa zako na picha ili zilingane na kitambulisho/benki.'
                          : reason),
                      if (canResubmit) ...[
                        const SizedBox(height: 10),
                        ElevatedButton.icon(
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => LoanFormScreen(
                                  user: _user!,
                                  maxLimit: _limit,
                                  existingApp: _app,
                                  isResubmit: true,
                                ),
                              ),
                            );
                            await _refresh();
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
                    ] else ...[
                      Text(
                        'Kamilisha hatua 5 za maombi ili kuomba mkopo hadi \$$_limit.',
                      ),
                      const SizedBox(height: 10),
                    ],
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        onPressed: (status == 'Unverified' || canResubmit)
                            ? () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => LoanFormScreen(
                                      user: _user!,
                                      maxLimit: _limit,
                                      existingApp: _app,
                                      isResubmit: canResubmit,
                                    ),
                                  ),
                                );
                                await _refresh();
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
                              : (canResubmit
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
                            child: Text(refLink,
                                style: const TextStyle(fontSize: 12)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: refLink));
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
                  onPressed: () => _openInfoDialog(
                    'Privacy Policy',
                    'Payvex Loan hukusanya taarifa binafsi, maelezo ya benki, na picha za kitambulisho kwa ajili ya uhakiki wa mkopo na usalama pekee.',
                  ),
                  child: const Text('Privacy Policy'),
                ),
                const Text('•'),
                TextButton(
                  onPressed: () => _openInfoDialog(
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

class LoanFormScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final int maxLimit;
  final Map<String, dynamic>? existingApp;
  final bool isResubmit;

  const LoanFormScreen({
    super.key,
    required this.user,
    required this.maxLimit,
    this.existingApp,
    required this.isResubmit,
  });

  @override
  State<LoanFormScreen> createState() => _LoanFormScreenState();
}

class _LoanFormScreenState extends State<LoanFormScreen> {
  int _step = 0;
  List<String> _extraLabels = [];
  final Map<String, TextEditingController> _extraCtrls = {};

  late final TextEditingController _fullName;
  late final TextEditingController _dob;
  String _gender = 'Male';
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _country;
  late final TextEditingController _city;
  late final TextEditingController _postal;

  String _employment = 'Employed Full-Time';
  late final TextEditingController _income;
  late final TextEditingController _emergName;
  late final TextEditingController _emergPhone;
  late final TextEditingController _emergRel;

  late final TextEditingController _amount;
  int _duration = 30;
  late final TextEditingController _purpose;
  late final TextEditingController _bankName;
  late final TextEditingController _bankAcc;

  String _idType = 'National ID';
  String _idFront = '';
  String _idBack = '';
  String _selfie = '';

  late final TextEditingController _pin;
  bool _agreed = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existingApp;
    _fullName = TextEditingController(
        text: (e?['fullName'] ?? widget.user['fullName'] ?? '').toString());
    _dob = TextEditingController(text: (e?['dob'] ?? '').toString());
    _gender = (e?['gender'] ?? 'Male').toString();
    _phone = TextEditingController(
        text: (e?['phone'] ?? widget.user['phone'] ?? '').toString());
    _email = TextEditingController(text: (e?['email'] ?? '').toString());
    _country = TextEditingController(text: (e?['country'] ?? 'Kenya').toString());
    _city = TextEditingController(text: (e?['city'] ?? '').toString());
    _postal = TextEditingController(text: (e?['postal'] ?? '').toString());

    _employment = (e?['employment'] ?? 'Employed Full-Time').toString();
    _income = TextEditingController(text: (e?['income'] ?? '').toString());
    _emergName = TextEditingController(text: (e?['emergName'] ?? '').toString());
    _emergPhone =
        TextEditingController(text: (e?['emergPhone'] ?? '').toString());
    _emergRel = TextEditingController(text: (e?['emergRel'] ?? '').toString());

    _amount = TextEditingController(text: (e?['loanAmount'] ?? '').toString());
    _duration = int.tryParse((e?['duration'] ?? '30').toString()) ?? 30;
    _purpose = TextEditingController(text: (e?['purpose'] ?? '').toString());
    _bankName = TextEditingController(text: (e?['bankName'] ?? '').toString());
    _bankAcc =
        TextEditingController(text: (e?['bankAccount'] ?? '').toString());

    _idType = (e?['idType'] ?? 'National ID').toString();
    _idFront = (e?['idFrontPath'] ?? '').toString();
    _idBack = (e?['idBackPath'] ?? '').toString();
    _selfie = (e?['selfiePath'] ?? '').toString();

    _pin = TextEditingController(text: (e?['pin'] ?? '').toString());
    _initExtras();
  }

  Future<void> _initExtras() async {
    final s = await loadAppSettings();
    final raw = (s['customFields'] as List<dynamic>? ?? []);
    final labels = raw.map((x) => x.toString()).toList();
    final saved = widget.existingApp?['customAnswers'] is Map
        ? Map<String, dynamic>.from(widget.existingApp!['customAnswers'] as Map)
        : <String, dynamic>{};
    for (final l in labels) {
      _extraCtrls[l] = TextEditingController(text: (saved[l] ?? '').toString());
    }
    setState(() => _extraLabels = labels);
  }

  Future<void> _pickPhoto(String which) async {
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked == null) return;
    setState(() {
      if (which == 'front') _idFront = picked.path;
      if (which == 'back') _idBack = picked.path;
      if (which == 'selfie') _selfie = picked.path;
    });
  }

  void _msg(String m) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  void _goNext() {
    if (_step == 0) {
      if (_fullName.text.trim().isEmpty ||
          _dob.text.trim().isEmpty ||
          _phone.text.trim().isEmpty ||
          _email.text.trim().isEmpty ||
          _city.text.trim().isEmpty) {
        _msg('Kamilisha sehemu zote za Hatua ya 1.');
        return;
      }
    } else if (_step == 1) {
      if (_income.text.trim().isEmpty ||
          _emergName.text.trim().isEmpty ||
          _emergPhone.text.trim().isEmpty ||
          _emergRel.text.trim().isEmpty) {
        _msg('Kamilisha sehemu zote za Hatua ya 2.');
        return;
      }
    } else if (_step == 2) {
      final amt = double.tryParse(_amount.text.trim()) ?? 0;
      if (amt <= 0 ||
          amt > widget.maxLimit ||
          _purpose.text.trim().isEmpty ||
          _bankName.text.trim().isEmpty ||
          _bankAcc.text.trim().isEmpty) {
        _msg(
            'Weka kiasi halali (hadi \$${widget.maxLimit}), madhumuni, benki na akaunti.');
        return;
      }
    } else if (_step == 3) {
      if (_idFront.isEmpty || _idBack.isEmpty || _selfie.isEmpty) {
        _msg('Pakia picha zote 3: ID Front, ID Back, na Selfie.');
        return;
      }
    }
    setState(() => _step++);
  }

  Future<void> _submitForm() async {
    final p = _pin.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(p)) {
      _msg('PIN lazima iwe tarakimu 4.');
      return;
    }
    if (!_agreed) {
      _msg('Kubali sheria na masharti kwanza.');
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final answers = <String, String>{};
    for (final l in _extraLabels) {
      answers[l] = _extraCtrls[l]?.text.trim() ?? '';
    }

    final payload = <String, dynamic>{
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
      'bankAccount': _bankAcc.text.trim(),
      'idType': _idType,
      'idFrontPath': _idFront,
      'idBackPath': _idBack,
      'selfiePath': _selfie,
      'pin': p,
      'customAnswers': answers,
      'status': 'Waiting for approval',
      'adminReason': '',
      'submittedAt': DateTime.now().toString().substring(0, 16),
    };

    final apps = await loadAppsList();
    bool replaced = false;
    for (int i = 0; i < apps.length; i++) {
      if ((apps[i]['userPhone'] ?? '').toString() ==
          widget.user['phone'].toString()) {
        apps[i] = payload;
        replaced = true;
        break;
      }
    }
    if (!replaced) apps.add(payload);
    await saveAppsList(apps);

    messenger.showSnackBar(
      const SnackBar(content: Text('Ombi limetumwa! Hali: Waiting for approval.')),
    );
    navigator.pop();
  }

  Widget _photoBox(String label, String path, VoidCallback onTap) {
    final ok = path.isNotEmpty && File(path).existsSync();
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 110,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.teal.shade300),
        ),
        child: ok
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
    final titles = [
      'Hatua 1: Binafsi & Mawasiliano',
      'Hatua 2: Kazi/Biashara & Dharura',
      'Hatua 3: Mkopo & Benki',
      'Hatua 4: Utambulisho & Picha',
      'Hatua 5: PIN & Uthibitisho',
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isResubmit
            ? 'Resubmit Ombi (${_step + 1}/5)'
            : 'Fomu ya Mkopo (${_step + 1}/5)'),
        backgroundColor: const Color(0xFF0F766E),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          LinearProgressIndicator(value: (_step + 1) / 5),
          const SizedBox(height: 12),
          Text(titles[_step],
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
              initialValue: _gender,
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
              initialValue: _employment,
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
              initialValue: _duration,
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
                controller: _bankAcc,
                decoration: const InputDecoration(
                    labelText: 'Nambari ya Akaunti ya Benki *')),
          ] else if (_step == 3) ...[
            DropdownButtonFormField<String>(
              initialValue: _idType,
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
                    child: _photoBox(
                        'ID Front', _idFront, () => _pickPhoto('front'))),
                const SizedBox(width: 8),
                Expanded(
                    child:
                        _photoBox('ID Back', _idBack, () => _pickPhoto('back'))),
                const SizedBox(width: 8),
                Expanded(
                    child: _photoBox(
                        'Selfie', _selfie, () => _pickPhoto('selfie'))),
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
            ..._extraLabels.map((lbl) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: _extraCtrls[lbl],
                    decoration: InputDecoration(labelText: '$lbl *'),
                  ),
                )),
            CheckboxListTile(
              value: _agreed,
              onChanged: (v) => setState(() => _agreed = v ?? false),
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
                  onPressed: _step < 4 ? _goNext : _submitForm,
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

class AdminDashboardScreen extends StatefulWidget {
  final Future<void> Function() onLogout;
  const AdminDashboardScreen({super.key, required this.onLogout});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  List> _apps = [];
  List> _users = [];
  final TextEditingController _refCtrl = TextEditingController();
  final TextEditingController _fieldCtrl = TextEditingController();
  List<String> _extraFields = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final apps = await loadAppsList();
    final users = await loadUsersList();
    final settings = await loadAppSettings();
    final raw = (settings['customFields'] as List<dynamic>? ?? []);
    setState(() {
      _apps = apps;
      _users = users;
      _refCtrl.text = (settings['baseReferralUrl'] ?? '').toString();
      _extraFields = raw.map((x) => x.toString()).toList();
    });
  }

  Future<void> _saveRef() async {
    final messenger = ScaffoldMessenger.of(context);
    final s = await loadAppSettings();
    s['baseReferralUrl'] = _refCtrl.text.trim();
    await saveAppSettings(s);
    messenger.showSnackBar(
      const SnackBar(content: Text('Kiungo kikuu cha rufaa kimehifadhiwa.')),
    );
  }

  Future<void> _addField() async {
    final t = _fieldCtrl.text.trim();
    if (t.isEmpty) return;
    _extraFields.add(t);
    final s = await loadAppSettings();
    s['customFields'] = _extraFields;
    await saveAppSettings(s);
    _fieldCtrl.clear();
    setState(() {});
  }

  Future<void> _delField(int i) async {
    _extraFields.removeAt(i);
    final s = await loadAppSettings();
    s['customFields'] = _extraFields;
    await saveAppSettings(s);
    setState(() {});
  }

  Future<void> _decide(int idx, String status, String reason) async {
    final messenger = ScaffoldMessenger.of(context);
    _apps[idx]['status'] = status;
    _apps[idx]['adminReason'] = reason;
    await saveAppsList(_apps);
    messenger.showSnackBar(
      SnackBar(content: Text('Hali imebadilishwa kuwa: $status')),
    );
    setState(() {});
  }

  Widget _imgBox(String path, String title) {
    final ok = path.isNotEmpty && File(path).existsSync();
    return Column(
      children: [
        Text(title,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Container(
          height: 85,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(8),
          ),
          child: ok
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
        title: const Text('Admin — $kAdminName',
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
                          controller: _refCtrl,
                          decoration: const InputDecoration(
                              isDense: true, labelText: 'Base Referral URL'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _saveRef,
                        child: const Text('Hifadhi'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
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
                          controller: _fieldCtrl,
                          decoration: const InputDecoration(
                              isDense: true,
                              labelText: 'Swali / Kipengele kipya'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _addField,
                        child: const Text('+ Ongeza'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...List.generate(
                    _extraFields.length,
                    (i) => ListTile(
                      dense: true,
                      title: Text(_extraFields[i]),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _delField(i),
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
            Map<String, dynamic>? uObj;
            for (final u in _users) {
              if ((u['phone'] ?? '').toString() ==
                  (a['userPhone'] ?? '').toString()) {
                uObj = u;
                break;
              }
            }
            final avatarPath = (uObj?['profilePicPath'] ?? '').toString();
            String statusChoice =
                (a['status'] ?? 'Waiting for approval').toString();
            final reasonInput =
                TextEditingController(text: (a['adminReason'] ?? '').toString());
            final extraMap = a['customAnswers'] is Map
                ? Map<String, dynamic>.from(a['customAnswers'] as Map)
                : <String, dynamic>{};

            return StatefulBuilder(builder: (ctx, setCard) {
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
                            backgroundImage: (avatarPath.isNotEmpty &&
                                    File(avatarPath).existsSync())
                                ? FileImage(File(avatarPath))
                                : null,
                            child: (avatarPath.isEmpty ||
                                    !File(avatarPath).existsSync())
                                ? const Icon(Icons.person)
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text((a['fullName'] ?? '').toString(),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15)),
                                Text('${a['phone']} • ${a['email']}',
                                    style: const TextStyle(fontSize: 12)),
                              ],
                            ),
                          ),
                          Chip(label: Text((a['status'] ?? '').toString())),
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
                      if (extraMap.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        ...extraMap.entries.map((e) => Text(
                            '${e.key}: ${e.value}',
                            style: const TextStyle(fontWeight: FontWeight.w600))),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                              child: _imgBox(
                                  (a['idFrontPath'] ?? '').toString(),
                                  'ID Front')),
                          const SizedBox(width: 8),
                          Expanded(
                              child: _imgBox(
                                  (a['idBackPath'] ?? '').toString(),
                                  'ID Back')),
                          const SizedBox(width: 8),
                          Expanded(
                              child: _imgBox(
                                  (a['selfiePath'] ?? '').toString(),
                                  'Selfie')),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: statusChoice,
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
                          if (v != null) setCard(() => statusChoice = v);
                        },
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: reasonInput,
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
                          onPressed: () => _decide(
                              idx, statusChoice, reasonInput.text.trim()),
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
