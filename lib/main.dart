import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PayvexLoanApp());
}

const Color kNavy = Color(0xFF0A192F);
const Color kNavyLight = Color(0xFF172A45);
const Color kGreen = Color(0xFF00C853);
const Color kBgLight = Color(0xFFF4F6F9);
const Color kBorderGray = Color(0xFFD0D7DE);

const String kStorageAppsKey = 'payvex_apps_v2';
const String kStorageUsersKey = 'payvex_users_v2';
const String kStorageUserKey = 'payvex_current_user_v2';
const String kStorageConfigKey = 'payvex_config_v2';

const String kAdminName = 'meshack';
const String kAdminCanonicalPhone = '794363801';
const String kAdminPassword = '3690';

const double kBaseLoanLimitUsd = 500.0;
const double kReferralBonusUsd = 0.89;

String digitsOnly(String input) => input.replaceAll(RegExp(r'\D'), '');

String canonicalPhone(String input) {
  final d = digitsOnly(input);
  return d.length >= 9 ? d.substring(d.length - 9) : d;
}

bool isAdminCredentials(String name, String phone, String password) {
  return name.trim().toLowerCase() == kAdminName &&
      canonicalPhone(phone) == kAdminCanonicalPhone &&
      password.trim() == kAdminPassword;
}

String referralCodeForPhone(String phone) {
  final d = canonicalPhone(phone);
  return d.isNotEmpty ? 'PVX$d' : 'PVXUSER';
}

String buildReferralLink(String template, String phone) {
  final code = referralCodeForPhone(phone);
  final clean = template.trim();
  if (clean.isEmpty) {
    return 'https://payvexloan.app/join?ref=$code';
  }
  if (clean.contains('{code}')) {
    return clean.replaceAll('{code}', code);
  }
  if (clean.contains('ref=')) {
    return clean;
  }
  final sep = clean.contains('?') ? '&' : '?';
  return '$clean${sep}ref=$code';
}

String? extractReferralCode(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  final qRef = uri?.queryParameters['ref']?.trim().toUpperCase();
  if (qRef != null && qRef.isNotEmpty) return qRef;

  final match = RegExp(r'ref=([A-Za-z0-9_-]+)', caseSensitive: false)
      .firstMatch(trimmed);
  if (match != null) return match.group(1)!.trim().toUpperCase();

  if (trimmed.toUpperCase().startsWith('PVX')) {
    return trimmed.toUpperCase();
  }
  final pDigits = canonicalPhone(trimmed);
  if (pDigits.length >= 7) return 'PVX$pDigits';
  return null;
}

Future?> pickImageSafe() async {
  try {
    final dynamic res = await FilePicker.pickFiles(type: FileType.image);
    if (res == null) return null;
    final dynamic files = res.files;
    if (files == null || files.isEmpty) return null;
    final dynamic first = files.first;
    final String name = (first.name ?? '').toString();
    final String path = (first.path ?? '').toString();
    if (name.isEmpty && path.isEmpty) return null;
    return {
      'name': name.isNotEmpty ? name : path.split('/').last,
      'path': path,
    };
  } catch (_) {
    return null;
  }
}

class HyphenatedDateFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = digitsOnly(newValue.text);
    final clamped = raw.length > 8 ? raw.substring(0, 8) : raw;
    final buf = StringBuffer();
    for (int i = 0; i < clamped.length; i++) {
      if (i == 4 || i == 6) {
        buf.write('-');
      }
      buf.write(clamped[i]);
    }
    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class CustomDetailItem {
  String id;
  String title;
  String value;
  bool enabled;

  CustomDetailItem({
    required this.id,
    required this.title,
    required this.value,
    this.enabled = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'value': value,
        'enabled': enabled,
      };

  factory CustomDetailItem.fromJson(Map<String, dynamic> json) {
    return CustomDetailItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      value: json['value'] as String? ?? '',
      enabled: json['enabled'] as bool? ?? true,
    );
  }
}

class AppConfig {
  String referralBaseLink;
  List<CustomDetailItem> customDetails;

  AppConfig({
    this.referralBaseLink = 'https://payvexloan.app/join?ref={code}',
    List<CustomDetailItem>? customDetails,
  }) : customDetails = customDetails ?? [];

  Map<String, dynamic> toJson() => {
        'referralBaseLink': referralBaseLink,
        'customDetails': customDetails.map((e) => e.toJson()).toList(),
      };

  factory AppConfig.fromJson(Map<String, dynamic> json) {
    final list = (json['customDetails'] as List<dynamic>? ?? [])
        .map((e) => CustomDetailItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return AppConfig(
      referralBaseLink:
          (json['referralBaseLink'] as String?)?.trim().isNotEmpty == true
              ? (json['referralBaseLink'] as String).trim()
              : 'https://payvexloan.app/join?ref={code}',
      customDetails: list,
    );
  }
}

enum ApprovalStatus {
  unverifiedPending,
  submittedPendingReview,
  approved,
  rejected,
}

String statusLabel(ApprovalStatus s) {
  switch (s) {
    case ApprovalStatus.unverifiedPending:
      return 'Unverified';
    case ApprovalStatus.submittedPendingReview:
      return 'Waiting for approval';
    case ApprovalStatus.approved:
      return 'Approved';
    case ApprovalStatus.rejected:
      return 'Rejected';
  }
}

Color statusBadgeColor(ApprovalStatus s) {
  switch (s) {
    case ApprovalStatus.approved:
      return kGreen;
    case ApprovalStatus.rejected:
      return Colors.red;
    case ApprovalStatus.submittedPendingReview:
      return Colors.amber.shade400;
    case ApprovalStatus.unverifiedPending:
      return Colors.white70;
  }
}

class UserAccount {
  final String fullName;
  final String phoneNumber;
  final String password;
  String? profileImagePath;
  bool isAdmin;
  ApprovalStatus status;
  String? referredByCode;
  bool referralRewardClaimed;
  int successfulReferrals;
  double referralEarningsUsd;

  UserAccount({
    required this.fullName,
    required this.phoneNumber,
    required this.password,
    this.profileImagePath,
    this.isAdmin = false,
    this.status = ApprovalStatus.unverifiedPending,
    this.referredByCode,
    this.referralRewardClaimed = false,
    this.successfulReferrals = 0,
    this.referralEarningsUsd = 0.0,
  });

  double get availableLimitUsd => kBaseLoanLimitUsd + referralEarningsUsd;

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'phoneNumber': phoneNumber,
        'password': password,
        'profileImagePath': profileImagePath,
        'isAdmin': isAdmin,
        'status': status.name,
        'referredByCode': referredByCode,
        'referralRewardClaimed': referralRewardClaimed,
        'successfulReferrals': successfulReferrals,
        'referralEarningsUsd': referralEarningsUsd,
      };

  factory UserAccount.fromJson(Map<String, dynamic> json) {
    return UserAccount(
      fullName: json['fullName'] as String? ?? '',
      phoneNumber: json['phoneNumber'] as String? ?? '',
      password: json['password'] as String? ?? '',
      profileImagePath: json['profileImagePath'] as String?,
      isAdmin: json['isAdmin'] as bool? ?? false,
      status: ApprovalStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => ApprovalStatus.unverifiedPending,
      ),
      referredByCode: json['referredByCode'] as String?,
      referralRewardClaimed: json['referralRewardClaimed'] as bool? ?? false,
      successfulReferrals: (json['successfulReferrals'] as num?)?.toInt() ?? 0,
      referralEarningsUsd:
          (json['referralEarningsUsd'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class LoanApplicationRecord {
  final String applicationId;
  final int submittedAtMs;
  final String accountName;
  final String accountPhone;
  final String fullName;
  final String dateOfBirth;
  final String gender;
  final String phoneNumber;
  final String email;
  final String country;
  final String city;
  final String postalCode;
  final String employmentStatus;
  final String employerOrBusiness;
  final String monthlyIncome;
  final String emergencyContactName;
  final String emergencyContactPhone;
  final String relationship;
  final double loanAmountUsd;
  final int durationDays;
  final String loanPurpose;
  final String bankCountry;
  final String bankName;
  final String accountHolderName;
  final String accountNumberOrIban;
  final String swiftOrRouting;
  final String idType;
  final String frontIdFileName;
  final String backIdFileName;
  final String selfieFileName;
  final bool agreementAccepted;
  final String pinCode;
  final String? referredByCode;
  final Map<String, String> extraDetails;
  ApprovalStatus status;

  LoanApplicationRecord({
    required this.applicationId,
    required this.submittedAtMs,
    required this.accountName,
    required this.accountPhone,
    required this.fullName,
    required this.dateOfBirth,
    required this.gender,
    required this.phoneNumber,
    required this.email,
    required this.country,
    required this.city,
    required this.postalCode,
    required this.employmentStatus,
    required this.employerOrBusiness,
    required this.monthlyIncome,
    required this.emergencyContactName,
    required this.emergencyContactPhone,
    required this.relationship,
    required this.loanAmountUsd,
    required this.durationDays,
    required this.loanPurpose,
    required this.bankCountry,
    required this.bankName,
    required this.accountHolderName,
    required this.accountNumberOrIban,
    required this.swiftOrRouting,
    required this.idType,
    required this.frontIdFileName,
    required this.backIdFileName,
    required this.selfieFileName,
    required this.agreementAccepted,
    required this.pinCode,
    this.referredByCode,
    this.extraDetails = const {},
    this.status = ApprovalStatus.submittedPendingReview,
  });

  Map<String, dynamic> toJson() => {
        'applicationId': applicationId,
        'submittedAtMs': submittedAtMs,
        'accountName': accountName,
        'accountPhone': accountPhone,
        'fullName': fullName,
        'dateOfBirth': dateOfBirth,
        'gender': gender,
        'phoneNumber': phoneNumber,
        'email': email,
        'country': country,
        'city': city,
        'postalCode': postalCode,
        'employmentStatus': employmentStatus,
        'employerOrBusiness': employerOrBusiness,
        'monthlyIncome': monthlyIncome,
        'emergencyContactName': emergencyContactName,
        'emergencyContactPhone': emergencyContactPhone,
        'relationship': relationship,
        'loanAmountUsd': loanAmountUsd,
        'durationDays': durationDays,
        'loanPurpose': loanPurpose,
        'bankCountry': bankCountry,
        'bankName': bankName,
        'accountHolderName': accountHolderName,
        'accountNumberOrIban': accountNumberOrIban,
        'swiftOrRouting': swiftOrRouting,
        'idType': idType,
        'frontIdFileName': frontIdFileName,
        'backIdFileName': backIdFileName,
        'selfieFileName': selfieFileName,
        'agreementAccepted': agreementAccepted,
        'pinCode': pinCode,
        'referredByCode': referredByCode,
        'extraDetails': extraDetails,
        'status': status.name,
      };

  factory LoanApplicationRecord.fromJson(Map<String, dynamic> json) {
    final appId = json['applicationId'] as String? ?? '';
    final ms = int.tryParse(appId.replaceFirst('PVX-', '')) ?? 0;
    final rawExtra = json['extraDetails'] as Map<String, dynamic>? ?? {};
    return LoanApplicationRecord(
      applicationId: appId,
      submittedAtMs: (json['submittedAtMs'] as num?)?.toInt() ?? ms,
      accountName: json['accountName'] as String? ?? '',
      accountPhone: json['accountPhone'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      dateOfBirth: json['dateOfBirth'] as String? ?? '',
      gender: json['gender'] as String? ?? '',
      phoneNumber: json['phoneNumber'] as String? ?? '',
      email: json['email'] as String? ?? '',
      country: json['country'] as String? ?? '',
      city: json['city'] as String? ?? '',
      postalCode: json['postalCode'] as String? ?? '',
      employmentStatus: json['employmentStatus'] as String? ?? '',
      employerOrBusiness: json['employerOrBusiness'] as String? ?? '',
      monthlyIncome: json['monthlyIncome'] as String? ?? '',
      emergencyContactName: json['emergencyContactName'] as String? ?? '',
      emergencyContactPhone: json['emergencyContactPhone'] as String? ?? '',
      relationship: json['relationship'] as String? ?? '',
      loanAmountUsd: (json['loanAmountUsd'] as num?)?.toDouble() ?? 0,
      durationDays: (json['durationDays'] as num?)?.toInt() ?? 30,
      loanPurpose: json['loanPurpose'] as String? ?? '',
      bankCountry: json['bankCountry'] as String? ?? '',
      bankName: json['bankName'] as String? ?? '',
      accountHolderName: json['accountHolderName'] as String? ?? '',
      accountNumberOrIban: json['accountNumberOrIban'] as String? ?? '',
      swiftOrRouting: json['swiftOrRouting'] as String? ?? '',
      idType: json['idType'] as String? ?? '',
      frontIdFileName: json['frontIdFileName'] as String? ?? '',
      backIdFileName: json['backIdFileName'] as String? ?? '',
      selfieFileName: json['selfieFileName'] as String? ?? '',
      agreementAccepted: json['agreementAccepted'] as bool? ?? false,
      pinCode: json['pinCode'] as String? ?? '',
      referredByCode: json['referredByCode'] as String?,
      extraDetails: rawExtra.map((k, v) => MapEntry(k, v?.toString() ?? '')),
      status: ApprovalStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => ApprovalStatus.submittedPendingReview,
      ),
    );
  }
}

class LocalStore {
  static Future<List<LoanApplicationRecord>> loadApps() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kStorageAppsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = (jsonDecode(raw) as List<dynamic>)
        .map((e) => LoanApplicationRecord.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => b.submittedAtMs.compareTo(a.submittedAtMs));
    return list;
  }

  static Future<void> saveApps(List<LoanApplicationRecord> apps) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      kStorageAppsKey,
      jsonEncode(apps.map((e) => e.toJson()).toList()),
    );
  }

  static Future<List<UserAccount>> loadAllUsers() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kStorageUsersKey);
    if (raw == null || raw.isEmpty) return [];
    return (jsonDecode(raw) as List<dynamic>)
        .map((e) => UserAccount.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<void> saveAllUsers(List<UserAccount> users) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      kStorageUsersKey,
      jsonEncode(users.map((e) => e.toJson()).toList()),
    );
  }

  static Future<UserAccount?> loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kStorageUserKey);
    if (raw == null || raw.isEmpty) return null;
    return UserAccount.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  static Future<void> saveUser(UserAccount? user) async {
    final prefs = await SharedPreferences.getInstance();
    if (user == null) {
      await prefs.remove(kStorageUserKey);
      return;
    }
    await prefs.setString(kStorageUserKey, jsonEncode(user.toJson()));
    final users = await loadAllUsers();
    final idx = users.indexWhere(
      (u) => canonicalPhone(u.phoneNumber) == canonicalPhone(user.phoneNumber),
    );
    if (idx >= 0) {
      users[idx] = user;
    } else {
      users.add(user);
    }
    await saveAllUsers(users);
  }

  static Future<bool> creditReferralOnSubmission({
    required String applicantPhone,
    required String? refCode,
  }) async {
    final cleanCode = extractReferralCode(refCode ?? '');
    if (cleanCode == null || cleanCode.isEmpty) return false;

    final users = await loadAllUsers();
    final current = await loadUser();

    int applicantIdx = users.indexWhere(
      (u) => canonicalPhone(u.phoneNumber) == canonicalPhone(applicantPhone),
    );

    if (applicantIdx >= 0 && users[applicantIdx].referralRewardClaimed) {
      return false;
    }

    bool credited = false;
    for (int i = 0; i < users.length; i++) {
      if (referralCodeForPhone(users[i].phoneNumber).toUpperCase() ==
          cleanCode.toUpperCase()) {
        if (canonicalPhone(users[i].phoneNumber) ==
            canonicalPhone(applicantPhone)) {
          return false;
        }
        users[i].successfulReferrals += 1;
        users[i].referralEarningsUsd += kReferralBonusUsd;
        credited = true;

        if (current != null &&
            canonicalPhone(current.phoneNumber) ==
                canonicalPhone(users[i].phoneNumber)) {
          current.successfulReferrals = users[i].successfulReferrals;
          current.referralEarningsUsd = users[i].referralEarningsUsd;
          await prefsSaveCurrentOnly(current);
        }
        break;
      }
    }

    if (applicantIdx >= 0) {
      users[applicantIdx].referralRewardClaimed = true;
      users[applicantIdx].referredByCode = cleanCode;
      if (current != null &&
          canonicalPhone(current.phoneNumber) ==
              canonicalPhone(applicantPhone)) {
        current.referralRewardClaimed = true;
        current.referredByCode = cleanCode;
        await prefsSaveCurrentOnly(current);
      }
    }

    await saveAllUsers(users);
    return credited;
  }

  static Future<void> prefsSaveCurrentOnly(UserAccount u) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kStorageUserKey, jsonEncode(u.toJson()));
  }

  static Future<AppConfig> loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kStorageConfigKey);
    if (raw == null || raw.isEmpty) return AppConfig();
    return AppConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  static Future<void> saveConfig(AppConfig cfg) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kStorageConfigKey, jsonEncode(cfg.toJson()));
  }
}

class PayvexLoanApp extends StatelessWidget {
  const PayvexLoanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Payvex Loan',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: kNavy,
        scaffoldBackgroundColor: kBgLight,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kNavy,
          primary: kNavy,
          secondary: kGreen,
        ),
        useMaterial3: true,
      ),
      home: const AuthScreen(),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _refCtrl = TextEditingController();

  List<LoanApplicationRecord> _apps = [];
  List<UserAccount> _users = [];
  AppConfig _config = AppConfig();
  UserAccount? _savedUser;
  bool _isLogin = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final apps = await LocalStore.loadApps();
    final users = await LocalStore.loadAllUsers();
    final last = await LocalStore.loadUser();
    final cfg = await LocalStore.loadConfig();
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _users = users;
      _savedUser = last;
      _config = cfg;
      _isLogin = last != null && last.password.isNotEmpty;
      if (_isLogin && last != null) {
        _nameCtrl.text = last.fullName;
        _phoneCtrl.text = last.phoneNumber;
      } else {
        _nameCtrl.clear();
        _phoneCtrl.clear();
      }
      _passwordCtrl.clear();
      _error = null;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      _nameCtrl.text.trim().isNotEmpty &&
      digitsOnly(_phoneCtrl.text).length >= 7 &&
      _passwordCtrl.text.trim().length >= 4;

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final password = _passwordCtrl.text.trim();

    if (isAdminCredentials(name, phone, password)) {
      final admin = UserAccount(
        fullName: name,
        phoneNumber: phone,
        password: password,
        isAdmin: true,
        status: ApprovalStatus.approved,
      );
      await LocalStore.saveUser(admin);
      if (!mounted) return;
      await _openHome(admin);
      return;
    }

    if (_isLogin) {
      UserAccount? found;
      for (final u in _users) {
        if (canonicalPhone(u.phoneNumber) == canonicalPhone(phone) &&
            u.fullName.trim().toLowerCase() == name.toLowerCase() &&
            u.password == password) {
          found = u;
          break;
        }
      }

      if (found == null &&
          _savedUser != null &&
          canonicalPhone(_savedUser!.phoneNumber) == canonicalPhone(phone) &&
          _savedUser!.fullName.trim().toLowerCase() == name.toLowerCase() &&
          _savedUser!.password == password) {
        found = _savedUser;
      }

      if (found == null) {
        setState(() => _error = 'Invalid name, phone number, or password.');
        return;
      }

      await LocalStore.saveUser(found);
      if (!mounted) return;
      await _openHome(found);
      return;
    }

    final exists = _users.any(
      (u) => canonicalPhone(u.phoneNumber) == canonicalPhone(phone),
    );
    if (exists) {
      setState(() =>
          _error = 'Account with this phone already exists. Tap Login.');
      return;
    }

    final existingApp = _apps
        .where((a) => canonicalPhone(a.accountPhone) == canonicalPhone(phone))
        .toList();

    final parsedRef = extractReferralCode(_refCtrl.text);
    final ownCode = referralCodeForPhone(phone);
    final validRef =
        (parsedRef != null && parsedRef != ownCode) ? parsedRef : null;

    final newUser = UserAccount(
      fullName: name,
      phoneNumber: phone,
      password: password,
      isAdmin: false,
      status: existingApp.isNotEmpty
          ? existingApp.first.status
          : ApprovalStatus.unverifiedPending,
      referredByCode: validRef,
    );

    await LocalStore.saveUser(newUser);
    if (!mounted) return;
    await _openHome(newUser);
  }

  Future<void> _openHome(UserAccount user) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HomeScreen(
          user: user,
          applications: _apps,
          config: _config,
          onUserChanged: (u) async => LocalStore.saveUser(u),
          onConfigChanged: (c) async {
            setState(() => _config = c);
            await LocalStore.saveConfig(c);
          },
          onAppSubmitted: (rec) async {
            setState(() {
              _apps.insert(0, rec);
              if (!user.isAdmin) {
                user.status = ApprovalStatus.submittedPendingReview;
              }
            });
            await LocalStore.saveApps(_apps);
            await LocalStore.creditReferralOnSubmission(
              applicantPhone: rec.accountPhone,
              refCode: rec.referredByCode ?? user.referredByCode,
            );
            final updatedMe = await LocalStore.loadUser();
            if (updatedMe != null && mounted) {
              setState(() {
                user.successfulReferrals = updatedMe.successfulReferrals;
                user.referralEarningsUsd = updatedMe.referralEarningsUsd;
                user.referralRewardClaimed = updatedMe.referralRewardClaimed;
              });
            }
            await LocalStore.saveUser(user);
          },
        ),
      ),
    );
    await _init();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: kNavy)),
      );
    }

    return Scaffold(
      appBar: const TopBar(title: 'PAYVEX LOAN', showBack: false),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kBorderGray),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: kBgLight,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: kBorderGray),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _isLogin = false;
                          _error = null;
                          _nameCtrl.clear();
                          _phoneCtrl.clear();
                          _passwordCtrl.clear();
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: !_isLogin ? kNavy : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Create Account',
                            style: TextStyle(
                              color: !_isLogin ? Colors.white : kNavy,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _isLogin = true;
                          _error = null;
                          if (_savedUser != null) {
                            _nameCtrl.text = _savedUser!.fullName;
                            _phoneCtrl.text = _savedUser!.phoneNumber;
                          }
                          _passwordCtrl.clear();
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _isLogin ? kNavy : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Login',
                            style: TextStyle(
                              color: _isLogin ? Colors.white : kNavy,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _isLogin ? 'Login' : 'Create Account',
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold, color: kNavy),
              ),
              const SizedBox(height: 14),
              const Text('Name',
                  style: TextStyle(fontWeight: FontWeight.w600, color: kNavy)),
              const SizedBox(height: 6),
              TextField(
                controller: _nameCtrl,
                onChanged: (_) => setState(() => _error = null),
                decoration: inputStyle('Enter your name'),
              ),
              const SizedBox(height: 12),
              const Text('Phone Number',
                  style: TextStyle(fontWeight: FontWeight.w600, color: kNavy)),
              const SizedBox(height: 6),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                onChanged: (_) => setState(() => _error = null),
                decoration: inputStyle('e.g. 0794363801'),
              ),
              const SizedBox(height: 12),
              const Text('Password',
                  style: TextStyle(fontWeight: FontWeight.w600, color: kNavy)),
              const SizedBox(height: 6),
              TextField(
                controller: _passwordCtrl,
                obscureText: true,
                onChanged: (_) => setState(() => _error = null),
                decoration: inputStyle('Enter password'),
              ),
              if (!_isLogin) ...[
                const SizedBox(height: 12),
                const Text('Referral Link or Code (Optional)',
                    style:
                        TextStyle(fontWeight: FontWeight.w600, color: kNavy)),
                const SizedBox(height: 6),
                TextField(
                  controller: _refCtrl,
                  onChanged: (_) => setState(() => _error = null),
                  decoration: inputStyle('Paste referral link or code'),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(
                      color: Colors.red, fontWeight: FontWeight.w600),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _canSubmit ? _submit : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kGreen,
                    disabledBackgroundColor: Colors.grey.shade300,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(
                    _isLogin ? 'Login' : 'Create Account',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final UserAccount user;
  final List<LoanApplicationRecord> applications;
  final AppConfig config;
  final Future<void> Function(UserAccount) onUserChanged;
  final Future<void> Function(AppConfig) onConfigChanged;
  final Future<void> Function(LoanApplicationRecord) onAppSubmitted;

  const HomeScreen({
    super.key,
    required this.user,
    required this.applications,
    required this.config,
    required this.onUserChanged,
    required this.onConfigChanged,
    required this.onAppSubmitted,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0; // 0 = Home, 1 = Loans, 2 = Profile
  bool _showReferCard = false;
  String? _generatedLink;

  ApprovalStatus get _currentStatus {
    final apps = widget.applications
        .where((a) =>
            canonicalPhone(a.accountPhone) ==
            canonicalPhone(widget.user.phoneNumber))
        .toList();
    if (apps.isNotEmpty) return apps.first.status;
    return widget.user.status;
  }

  Future<void> _pickAvatar() async {
    final picked = await pickImageSafe();
    final path = picked?['path'];
    if (path != null && path.isNotEmpty) {
      setState(() => widget.user.profileImagePath = path);
      await widget.onUserChanged(widget.user);
    }
  }

  Widget _avatar({double radius = 24}) {
    final p = widget.user.profileImagePath;
    final hasImg = p != null && p.isNotEmpty && File(p).existsSync();
    return GestureDetector(
      onTap: _pickAvatar,
      child: CircleAvatar(
        radius: radius,
        backgroundColor: Colors.white.withOpacity(0.18),
        backgroundImage: hasImg ? FileImage(File(p)) : null,
        child: !hasImg
            ? Icon(Icons.add_a_photo, color: Colors.white, size: radius * 0.85)
            : null,
      ),
    );
  }

  String get _referralLink =>
      _generatedLink ??
      buildReferralLink(widget.config.referralBaseLink, widget.user.phoneNumber);

  void _openLegalSheet(String title, String body) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold, color: kNavy),
            ),
            const SizedBox(height: 12),
            Text(
              body,
              style: const TextStyle(
                  fontSize: 14, color: Colors.black87, height: 1.5),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: kNavy,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = _currentStatus;
    final myApps = widget.applications
        .where((a) =>
            canonicalPhone(a.accountPhone) ==
            canonicalPhone(widget.user.phoneNumber))
        .toList();

    return Scaffold(
      appBar: const TopBar(title: 'PAYVEX LOAN', showBack: true),
      body: _tab == 0
          ? SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [kNavy, kNavyLight],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _avatar(radius: 26),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.user.fullName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const Text(
                                    'Tap photo to upload from gallery',
                                    style: TextStyle(
                                        color: Colors.white70, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                statusLabel(status),
                                style: TextStyle(
                                  color: statusBadgeColor(status),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Maximum Loan Limit',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '\$${widget.user.availableLimitUsd.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Referral Bonus: +\$${widget.user.referralEarningsUsd.toStringAsFixed(2)} (${widget.user.successfulReferrals} referral(s) • \$${kReferralBonusUsd.toStringAsFixed(2)} each)',
                          style: const TextStyle(
                            color: kGreen,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Quick Services',
                    style: TextStyle(
                        fontSize: 17, fontWeight: FontWeight.bold, color: kNavy),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => LoanFormScreen(
                              user: widget.user,
                              config: widget.config,
                              onSubmit: (rec) async {
                                await widget.onAppSubmitted(rec);
                                if (mounted) setState(() {});
                              },
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add, color: Colors.white),
                      label: const Text(
                        'Apply Loan',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kNavy,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        setState(() {
                          _showReferCard = !_showReferCard;
                          _generatedLink ??= buildReferralLink(
                            widget.config.referralBaseLink,
                            widget.user.phoneNumber,
                          );
                        });
                      },
                      icon: const Icon(Icons.card_giftcard, color: Colors.white),
                      label: const Text(
                        'Refer a Friend',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kGreen,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  if (_showReferCard) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: kBorderGray),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Refer and earn \$${kReferralBonusUsd.toStringAsFixed(2)} per successful person',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: kNavy,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: kBgLight,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: kBorderGray),
                            ),
                            child: SelectableText(
                              _referralLink,
                              style:
                                  const TextStyle(color: kNavy, fontSize: 13),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            height: 42,
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: _referralLink),
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text('Referral link copied.')),
                                );
                              },
                              icon: const Icon(Icons.copy, size: 18),
                              label: const Text('Copy Link'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: kNavy,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () => _openLegalSheet(
                          'Privacy Policy',
                          'Payvex Loan protects your personal information, contact details, ID verification records, and loan application data. Information is used strictly for loan review, account verification, and fraud prevention.',
                        ),
                        child: const Text(
                          'Privacy Policy',
                          style: TextStyle(
                              color: kNavy, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const Text('•', style: TextStyle(color: Colors.grey)),
                      TextButton(
                        onPressed: () => _openLegalSheet(
                          'Terms and Conditions',
                          'By applying for a loan on Payvex Loan, you confirm that all submitted details are accurate. Submitted applications remain Waiting for approval until reviewed by an administrator. Referral rewards of \$0.89 are credited per successful referred applicant.',
                        ),
                        child: const Text(
                          'Terms and Conditions',
                          style: TextStyle(
                              color: kNavy, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          : _tab == 1
              ? myApps.isEmpty
                  ? const Center(
                      child: Text('No loan applications submitted yet.'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: myApps.length,
                      itemBuilder: (_, i) {
                        final item = myApps[i];
                        return Card(
                          color: Colors.white,
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            title: Text(
                              '${item.applicationId} • \$${item.loanAmountUsd.toStringAsFixed(2)}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                                '${item.bankName} • ${item.durationDays} days • Feedback: ${statusLabel(item.status)}'),
                            trailing: Text(
                              statusLabel(item.status),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: item.status == ApprovalStatus.approved
                                    ? kGreen
                                    : item.status == ApprovalStatus.rejected
                                        ? Colors.red
                                        : Colors.amber.shade800,
                              ),
                            ),
                          ),
                        );
                      },
                    )
              : Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Card(
                        color: Colors.white,
                        child: ListTile(
                          leading: _avatar(radius: 22),
                          title: Text(widget.user.fullName,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(widget.user.phoneNumber),
                          trailing: Text(
                            statusLabel(status),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: status == ApprovalStatus.approved
                                  ? kGreen
                                  : status == ApprovalStatus.rejected
                                      ? Colors.red
                                      : Colors.amber.shade800,
                            ),
                          ),
                        ),
                      ),
                      if (widget.user.isAdmin) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AdminScreen(
                                    applications: widget.applications,
                                    config: widget.config,
                                    onConfigChanged: widget.onConfigChanged,
                                    onDecisionChanged: () async {
                                      if (mounted) setState(() {});
                                      await LocalStore.saveApps(
                                          widget.applications);
                                    },
                                  ),
                                ),
                              );
                              if (mounted) setState(() {});
                            },
                            icon: const Icon(Icons.admin_panel_settings,
                                color: Colors.white),
                            label: const Text(
                              'Admin Dashboard',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: kNavy,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Log Out',
                              style: TextStyle(color: Colors.red)),
                        ),
                      ),
                    ],
                  ),
                ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab,
        selectedItemColor: kNavy,
        onTap: (i) => setState(() => _tab = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.description), label: 'Loans'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class LoanFormScreen extends StatefulWidget {
  final UserAccount user;
  final AppConfig config;
  final Future<void> Function(LoanApplicationRecord) onSubmit;

  const LoanFormScreen({
    super.key,
    required this.user,
    required this.config,
    required this.onSubmit,
  });

  @override
  State<LoanFormScreen> createState() => _LoanFormScreenState();
}

class _LoanFormScreenState extends State<LoanFormScreen> {
  int _step = 0;
  bool _submitting = false;
  String? _error;

  double get _maxLimit => widget.user.availableLimitUsd;

  late final TextEditingController _nameCtrl =
      TextEditingController(text: widget.user.fullName);
  late final TextEditingController _phoneCtrl =
      TextEditingController(text: widget.user.phoneNumber);
  final TextEditingController _dobCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _countryCtrl = TextEditingController();
  final TextEditingController _cityCtrl = TextEditingController();
  final TextEditingController _postalCtrl = TextEditingController();
  String? _gender;

  String? _employment;
  final TextEditingController _employerCtrl = TextEditingController();
  final TextEditingController _incomeCtrl = TextEditingController();
  final TextEditingController _emergNameCtrl = TextEditingController();
  final TextEditingController _emergPhoneCtrl = TextEditingController();
  final TextEditingController _relCtrl = TextEditingController();

  late double _amount = _maxLimit >= 100 ? 100 : _maxLimit;
  int _days = 30;
  final TextEditingController _purposeCtrl = TextEditingController();
  final TextEditingController _bankCountryCtrl = TextEditingController();
  final TextEditingController _bankNameCtrl = TextEditingController();
  final TextEditingController _holderCtrl = TextEditingController();
  final TextEditingController _accNumCtrl = TextEditingController();
  final TextEditingController _swiftCtrl = TextEditingController();

  String? _idType;
  String? _frontId;
  String? _backId;
  String? _selfie;

  bool _agreed = false;
  final TextEditingController _pinCtrl = TextEditingController();
  final Map<String, TextEditingController> _extraCtrls = {};

  @override
  void initState() {
    super.initState();
    for (final item in widget.config.customDetails) {
      if (item.enabled) {
        _extraCtrls[item.id] = TextEditingController(text: item.value);
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _dobCtrl.dispose();
    _emailCtrl.dispose();
    _countryCtrl.dispose();
    _cityCtrl.dispose();
    _postalCtrl.dispose();
    _employerCtrl.dispose();
    _incomeCtrl.dispose();
    _emergNameCtrl.dispose();
    _emergPhoneCtrl.dispose();
    _relCtrl.dispose();
    _purposeCtrl.dispose();
    _bankCountryCtrl.dispose();
    _bankNameCtrl.dispose();
    _holderCtrl.dispose();
    _accNumCtrl.dispose();
    _swiftCtrl.dispose();
    _pinCtrl.dispose();
    for (final c in _extraCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _dobValid {
    final raw = digitsOnly(_dobCtrl.text);
    if (raw.length != 8) return false;
    final y = int.tryParse(raw.substring(0, 4)) ?? 0;
    final m = int.tryParse(raw.substring(4, 6)) ?? 0;
    final d = int.tryParse(raw.substring(6, 8)) ?? 0;
    return y >= 1900 &&
        y <= DateTime.now().year &&
        m >= 1 &&
        m <= 12 &&
        d >= 1 &&
        d <= 31;
  }

  String get _formattedDob {
    final raw = digitsOnly(_dobCtrl.text);
    if (raw.length == 8) {
      return '${raw.substring(0, 4)}-${raw.substring(4, 6)}-${raw.substring(6, 8)}';
    }
    return _dobCtrl.text.trim();
  }

  String? _validateStep() {
    if (_step == 0) {
      if (_nameCtrl.text.trim().isEmpty) return 'Enter full name.';
      if (!_dobValid) return 'Enter Date of Birth as YYYY-MM-DD.';
      if (_gender == null) return 'Select gender.';
      if (digitsOnly(_phoneCtrl.text).length < 7) return 'Enter phone number.';
      if (!_emailCtrl.text.contains('@')) return 'Enter valid email.';
      if (_countryCtrl.text.trim().length < 2) return 'Enter country.';
      if (_cityCtrl.text.trim().isEmpty) return 'Enter city.';
      if (_postalCtrl.text.trim().isEmpty) return 'Enter postal code.';
      return null;
    }
    if (_step == 1) {
      if (_employment == null) return 'Select employment status.';
      if (_employerCtrl.text.trim().isEmpty) return 'Enter employer/business.';
      if ((double.tryParse(_incomeCtrl.text.trim()) ?? 0) <= 0) {
        return 'Enter monthly income.';
      }
      if (_emergNameCtrl.text.trim().isEmpty) {
        return 'Enter emergency contact name.';
      }
      if (digitsOnly(_emergPhoneCtrl.text).length < 7) {
        return 'Enter emergency contact phone.';
      }
      if (_relCtrl.text.trim().isEmpty) return 'Enter relationship.';
      return null;
    }
    if (_step == 2) {
      if (_amount <= 0 || _amount > _maxLimit) return 'Invalid loan amount.';
      if (_purposeCtrl.text.trim().isEmpty) return 'Enter loan purpose.';
      if (_bankCountryCtrl.text.trim().isEmpty) return 'Enter bank country.';
      if (_bankNameCtrl.text.trim().isEmpty) return 'Enter bank name.';
      if (_holderCtrl.text.trim().isEmpty) return 'Enter account holder name.';
      if (_accNumCtrl.text.trim().isEmpty) {
        return 'Enter account number / IBAN.';
      }
      if (_swiftCtrl.text.trim().isEmpty) return 'Enter SWIFT/BIC/Routing.';
      return null;
    }
    if (_step == 3) {
      if (_idType == null) return 'Select ID type.';
      if (_frontId == null || _backId == null || _selfie == null) {
        return 'Upload Front ID, Back ID, and Selfie.';
      }
      return null;
    }
    if (!_agreed) return 'Accept the agreement.';
    if (_pinCtrl.text.length != 4) return 'Enter a 4-digit PIN.';
    return null;
  }

  void _next() {
    final err = _validateStep();
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _error = null;
      if (_step < 4) _step++;
    });
  }

  Future<void> _pickDoc(ValueChanged<String> done) async {
    final picked = await pickImageSafe();
    final name = picked?['name'];
    if (name != null && name.isNotEmpty) {
      setState(() {
        _error = null;
        done(name);
      });
    }
  }

  Future<void> _submit() async {
    final err = _validateStep();
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    if (_submitting) {
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });

    final extra = <String, String>{};
    for (final item in widget.config.customDetails) {
      if (item.enabled) {
        final v = _extraCtrls[item.id]?.text.trim() ?? '';
        extra[item.title] = v.isNotEmpty ? v : item.value;
      }
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final rec = LoanApplicationRecord(
      applicationId: 'PVX-$now',
      submittedAtMs: now,
      accountName: widget.user.fullName,
      accountPhone: widget.user.phoneNumber,
      fullName: _nameCtrl.text.trim(),
      dateOfBirth: _formattedDob,
      gender: _gender ?? 'N/A',
      phoneNumber: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      country: _countryCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      postalCode: _postalCtrl.text.trim(),
      employmentStatus: _employment ?? 'N/A',
      employerOrBusiness: _employerCtrl.text.trim(),
      monthlyIncome: _incomeCtrl.text.trim(),
      emergencyContactName: _emergNameCtrl.text.trim(),
      emergencyContactPhone: _emergPhoneCtrl.text.trim(),
      relationship: _relCtrl.text.trim(),
      loanAmountUsd: _amount,
      durationDays: _days,
      loanPurpose: _purposeCtrl.text.trim(),
      bankCountry: _bankCountryCtrl.text.trim(),
      bankName: _bankNameCtrl.text.trim(),
      accountHolderName: _holderCtrl.text.trim(),
      accountNumberOrIban: _accNumCtrl.text.trim(),
      swiftOrRouting: _swiftCtrl.text.trim(),
      idType: _idType ?? 'N/A',
      frontIdFileName: _frontId ?? 'N/A',
      backIdFileName: _backId ?? 'N/A',
      selfieFileName: _selfie ?? 'N/A',
      agreementAccepted: _agreed,
      pinCode: _pinCtrl.text.trim(),
      referredByCode: widget.user.referredByCode,
      extraDetails: extra,
      status: ApprovalStatus.submittedPendingReview,
    );

    await widget.onSubmit(rec);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Submitted: Waiting for approval')),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: TopBar(
        title: 'Step ${_step + 1} of 5',
        showBack: true,
        onBack: () {
          if (_step > 0) {
            setState(() {
              _error = null;
              _step--;
            });
          } else {
            Navigator.pop(context);
          }
        },
      ),
      body: Column(
        children: [
          LinearProgressIndicator(
            value: (_step + 1) / 5,
            color: kGreen,
            backgroundColor: Colors.grey.shade200,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: _stepBody(),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null) ...[
                  Text(_error!,
                      style: const TextStyle(
                          color: Colors.red, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _step < 4 ? _next : (_submitting ? null : _submit),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kGreen,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(
                      _step < 4 ? 'Next Step ${_step + 1}' : 'Submit Application',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepBody() {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Personal & Contact Details',
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold, color: kNavy)),
            const SizedBox(height: 12),
            const Text('Full Name'),
            TextField(controller: _nameCtrl, decoration: inputStyle('Full name')),
            const SizedBox(height: 10),
            const Text('Date of Birth (YYYY-MM-DD)'),
            TextField(
              controller: _dobCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                HyphenatedDateFormatter(),
              ],
              onChanged: (_) => setState(() => _error = null),
              decoration: inputStyle('YYYY-MM-DD (e.g. 1998-05-20)'),
            ),
            const SizedBox(height: 10),
            const Text('Gender'),
            DropdownButtonFormField<String>(
              value: _gender,
              decoration: inputStyle('Select gender'),
              items: const [
                DropdownMenuItem(value: 'Male', child: Text('Male')),
                DropdownMenuItem(value: 'Female', child: Text('Female')),
              ],
              onChanged: (v) => setState(() => _gender = v),
            ),
            const SizedBox(height: 10),
            const Text('Phone Number'),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: inputStyle('Phone number'),
            ),
            const SizedBox(height: 10),
            const Text('Email Address'),
            TextField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: inputStyle('name@example.com'),
            ),
            const SizedBox(height: 10),
            const Text('Country'),
            TextField(controller: _countryCtrl, decoration: inputStyle('Country')),
            const SizedBox(height: 10),
            const Text('City'),
            TextField(controller: _cityCtrl, decoration: inputStyle('City')),
            const SizedBox(height: 10),
            const Text('Postal Code'),
            TextField(
                controller: _postalCtrl, decoration: inputStyle('Postal code')),
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Employment & Emergency Contact',
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold, color: kNavy)),
            const SizedBox(height: 12),
            const Text('Employment Status'),
            DropdownButtonFormField<String>(
              value: _employment,
              decoration: inputStyle('Select status'),
              items: const [
                DropdownMenuItem(value: 'Employed', child: Text('Employed')),
                DropdownMenuItem(
                    value: 'Self-Employed', child: Text('Self-Employed')),
              ],
              onChanged: (v) => setState(() => _employment = v),
            ),
            const SizedBox(height: 10),
            const Text('Employer / Business'),
            TextField(
                controller: _employerCtrl, decoration: inputStyle('Employer')),
            const SizedBox(height: 10),
            const Text('Monthly Income (USD)'),
            TextField(
              controller: _incomeCtrl,
              keyboardType: TextInputType.number,
              decoration: inputStyle('e.g. 1200'),
            ),
            const SizedBox(height: 10),
            const Text('Emergency Contact Name'),
            TextField(
                controller: _emergNameCtrl, decoration: inputStyle('Name')),
            const SizedBox(height: 10),
            const Text('Emergency Contact Phone'),
            TextField(
              controller: _emergPhoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: inputStyle('Phone'),
            ),
            const SizedBox(height: 10),
            const Text('Relationship'),
            TextField(
                controller: _relCtrl, decoration: inputStyle('Relationship')),
          ],
        );
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Loan & Bank Account',
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold, color: kNavy)),
            const SizedBox(height: 12),
            Text('Amount: \$${_amount.toStringAsFixed(2)}'),
            Slider(
              value: _amount.clamp(50, _maxLimit),
              min: 50,
              max: _maxLimit > 50 ? _maxLimit : 500,
              activeColor: kGreen,
              onChanged: (v) => setState(() => _amount = v),
            ),
            const Text('Duration'),
            DropdownButtonFormField<int>(
              value: _days,
              decoration: inputStyle('Duration'),
              items: const [
                DropdownMenuItem(value: 14, child: Text('14 days')),
                DropdownMenuItem(value: 30, child: Text('30 days')),
                DropdownMenuItem(value: 60, child: Text('60 days')),
              ],
              onChanged: (v) => setState(() => _days = v ?? 30),
            ),
            const SizedBox(height: 10),
            const Text('Loan Purpose'),
            TextField(
                controller: _purposeCtrl, decoration: inputStyle('Purpose')),
            const SizedBox(height: 10),
            const Text('Bank Country'),
            TextField(
                controller: _bankCountryCtrl,
                decoration: inputStyle('Bank country')),
            const SizedBox(height: 10),
            const Text('Bank Name'),
            TextField(
                controller: _bankNameCtrl, decoration: inputStyle('Bank name')),
            const SizedBox(height: 10),
            const Text('Account Holder Name'),
            TextField(
                controller: _holderCtrl, decoration: inputStyle('Holder name')),
            const SizedBox(height: 10),
            const Text('Account Number / IBAN'),
            TextField(
                controller: _accNumCtrl,
                decoration: inputStyle('Account number')),
            const SizedBox(height: 10),
            const Text('SWIFT / BIC / Routing'),
            TextField(
                controller: _swiftCtrl,
                decoration: inputStyle('SWIFT / Routing')),
          ],
        );
      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('ID & Selfie Verification',
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold, color: kNavy)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _idType,
              decoration: inputStyle('Select ID type'),
              items: const [
                DropdownMenuItem(
                    value: 'National ID', child: Text('National ID')),
                DropdownMenuItem(value: 'Passport', child: Text('Passport')),
              ],
              onChanged: (v) => setState(() => _idType = v),
            ),
            const SizedBox(height: 12),
            _docButton('Front ID', _frontId, (n) => _frontId = n),
            const SizedBox(height: 10),
            _docButton('Back ID', _backId, (n) => _backId = n),
            const SizedBox(height: 10),
            _docButton('Live Selfie', _selfie, (n) => _selfie = n),
          ],
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Agreement & PIN',
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold, color: kNavy)),
            CheckboxListTile(
              value: _agreed,
              activeColor: kGreen,
              onChanged: (v) => setState(() => _agreed = v ?? false),
              title: const Text('I agree to loan terms and conditions.'),
            ),
            const SizedBox(height: 10),
            const Text('4-Digit PIN'),
            TextField(
              controller: _pinCtrl,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: inputStyle('4-digit PIN'),
            ),
            ...widget.config.customDetails.where((e) => e.enabled).map((item) {
              return Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title),
                    TextField(
                      controller: _extraCtrls[item.id],
                      decoration: inputStyle(item.value),
                    ),
                  ],
                ),
              );
            }),
          ],
        );
    }
  }

  Widget _docButton(String label, String? file, ValueChanged<String> onPicked) {
    return ListTile(
      tileColor: Colors.white,
      title: Text(label),
      subtitle: Text(file ?? 'Not selected'),
      trailing: ElevatedButton(
        onPressed: () => _pickDoc(onPicked),
        child: Text(file == null ? 'Upload' : 'Change'),
      ),
    );
  }
}

class AdminScreen extends StatefulWidget {
  final List<LoanApplicationRecord> applications;
  final AppConfig config;
  final Future<void> Function(AppConfig) onConfigChanged;
  final Future<void> Function() onDecisionChanged;

  const AdminScreen({
    super.key,
    required this.applications,
    required this.config,
    required this.onConfigChanged,
    required this.onDecisionChanged,
  });

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int _tab = 0;
  late final TextEditingController _refLinkCtrl =
      TextEditingController(text: widget.config.referralBaseLink);

  @override
  void dispose() {
    _refLinkCtrl.dispose();
    super.dispose();
  }

  void _showApplicationDetails(LoanApplicationRecord app) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.92,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              '${app.fullName} (${app.applicationId})',
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold, color: kNavy),
            ),
            const SizedBox(height: 4),
            Text(
              'Status: ${statusLabel(app.status)}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: app.status == ApprovalStatus.approved
                    ? kGreen
                    : app.status == ApprovalStatus.rejected
                        ? Colors.red
                        : Colors.amber.shade800,
              ),
            ),
            const Divider(height: 20),
            _detailRow('Account Name', app.accountName),
            _detailRow('Account Phone', app.accountPhone),
            _detailRow('Full Name', app.fullName),
            _detailRow('Date of Birth', app.dateOfBirth),
            _detailRow('Gender', app.gender),
            _detailRow('Phone Number', app.phoneNumber),
            _detailRow('Email', app.email),
            _detailRow('Country / City', '${app.country}, ${app.city}'),
            _detailRow('Postal Code', app.postalCode),
            _detailRow('Employment', app.employmentStatus),
            _detailRow('Employer / Business', app.employerOrBusiness),
            _detailRow('Monthly Income', '\$${app.monthlyIncome}'),
            _detailRow('Emergency Contact',
                '${app.emergencyContactName} (${app.emergencyContactPhone})'),
            _detailRow('Relationship', app.relationship),
            _detailRow(
                'Loan Amount', '\$${app.loanAmountUsd.toStringAsFixed(2)}'),
            _detailRow('Duration', '${app.durationDays} days'),
            _detailRow('Loan Purpose', app.loanPurpose),
            _detailRow('Bank Country', app.bankCountry),
            _detailRow('Bank Name', app.bankName),
            _detailRow('Account Holder', app.accountHolderName),
            _detailRow('Account / IBAN', app.accountNumberOrIban),
            _detailRow('SWIFT / Routing', app.swiftOrRouting),
            _detailRow('ID Type', app.idType),
            _detailRow('Front ID', app.frontIdFileName),
            _detailRow('Back ID', app.backIdFileName),
            _detailRow('Selfie', app.selfieFileName),
            _detailRow('Referred By', app.referredByCode ?? 'None'),
            ...app.extraDetails.entries
                .map((e) => _detailRow(e.key, e.value)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      setState(() => app.status = ApprovalStatus.approved);
                      await widget.onDecisionChanged();
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kGreen,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Approve'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      setState(() => app.status = ApprovalStatus.rejected);
                      await widget.onDecisionChanged();
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Reject'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 135,
            child: Text(
              '$label:',
              style: const TextStyle(
                  fontWeight: FontWeight.w600, color: Colors.black54),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? 'N/A' : value,
              style: const TextStyle(fontWeight: FontWeight.w600, color: kNavy),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editDetail(CustomDetailItem item) async {
    final titleCtrl = TextEditingController(text: item.title);
    final valCtrl = TextEditingController(text: item.value);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Detail'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: inputStyle('Title')),
            const SizedBox(height: 10),
            TextField(
                controller: valCtrl, decoration: inputStyle('Default / Hint')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) return;
              setState(() {
                item.title = titleCtrl.text.trim();
                item.value = valCtrl.text.trim();
              });
              await widget.onConfigChanged(widget.config);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  Future<void> _addDetail() async {
    final titleCtrl = TextEditingController();
    final valCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Custom Detail'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: inputStyle('Title')),
            const SizedBox(height: 10),
            TextField(
                controller: valCtrl, decoration: inputStyle('Default / Hint')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) return;
              setState(() {
                widget.config.customDetails.add(
                  CustomDetailItem(
                    id: 'd_${DateTime.now().millisecondsSinceEpoch}',
                    title: titleCtrl.text.trim(),
                    value: valCtrl.text.trim(),
                  ),
                );
              });
              await widget.onConfigChanged(widget.config);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const TopBar(title: 'Admin Dashboard', showBack: true),
      body: _tab == 0
          ? widget.applications.isEmpty
              ? const Center(child: Text('No applications yet.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: widget.applications.length,
                  itemBuilder: (_, i) {
                    final app = widget.applications[i];
                    return Card(
                      color: Colors.white,
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        onTap: () => _showApplicationDetails(app),
                        title: Text('${app.fullName} (${app.applicationId})'),
                        subtitle: Text(
                            '\$${app.loanAmountUsd.toStringAsFixed(2)} • ${statusLabel(app.status)} • Tap for all details'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: () async {
                                setState(
                                    () => app.status = ApprovalStatus.approved);
                                await widget.onDecisionChanged();
                              },
                              child: const Text('Approve',
                                  style: TextStyle(color: kGreen)),
                            ),
                            TextButton(
                              onPressed: () async {
                                setState(
                                    () => app.status = ApprovalStatus.rejected);
                                await widget.onDecisionChanged();
                              },
                              child: const Text('Reject',
                                  style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Set App / Referral Link to Share & Copy',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, color: kNavy)),
                const SizedBox(height: 8),
                TextField(
                  controller: _refLinkCtrl,
                  decoration: inputStyle('https://payvexloan.app/join?ref={code}'),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () async {
                    widget.config.referralBaseLink = _refLinkCtrl.text.trim();
                    await widget.onConfigChanged(widget.config);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Referral link saved.')),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kNavy,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Save Referral Link'),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Application Form Custom Details',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, color: kNavy)),
                    ElevatedButton(
                        onPressed: _addDetail, child: const Text('Add Detail')),
                  ],
                ),
                ...widget.config.customDetails.map(
                  (d) => ListTile(
                    title: Text(d.title),
                    subtitle: Text(d.value),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: kNavy),
                          onPressed: () => _editDetail(d),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () async {
                            setState(() => widget.config.customDetails.remove(d));
                            await widget.onConfigChanged(widget.config);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab,
        selectedItemColor: kNavy,
        onTap: (i) => setState(() => _tab = i),
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.assignment), label: 'Applications'),
          BottomNavigationBarItem(icon: Icon(Icons.edit), label: 'Edit / Link'),
        ],
      ),
    );
  }
}

class TopBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showBack;
  final VoidCallback? onBack;

  const TopBar({
    super.key,
    required this.title,
    this.showBack = true,
    this.onBack,
  });

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: kNavy,
      foregroundColor: Colors.white,
      automaticallyImplyLeading: false,
      leading: showBack
          ? IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: onBack ?? () => Navigator.pop(context),
            )
          : null,
      title: Text(
        title,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      ),
    );
  }
}

InputDecoration inputStyle(String hint) {
  return InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: kBorderGray),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: kNavy, width: 1.5),
    ),
  );
}
