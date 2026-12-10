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

const String kStorageAppsKey = 'payvex_loan_applications_v7';
const String kStorageUsersKey = 'payvex_accounts_registry_v7';
const String kStorageUserKey = 'payvex_current_user_v7';
const String kStorageFormConfigKey = 'payvex_form_field_config_v7';
const String kStorageCustomDetailsKey = 'payvex_custom_details_v7';

// Weka URL na Anon Key yako ya Supabase hapa chini ili mabadiliko ya fomu,
// referral link, na maombi yasambae kwa watumiaji wote muda wowote.
const String kSupabaseUrl = '';
const String kSupabaseAnonKey = '';
const String kSupabaseConfigTable = 'payvex_form_config';
const String kSupabaseAppsTable = 'payvex_loan_applications';

const String kAdminName = 'meshack';
const String kAdminCanonicalPhone = '794363801';
const double kBaseLoanLimitUsd = 500.0;
const double kReferralBonusUsd = 1.67;

String digitsOnly(String input) => input.replaceAll(RegExp(r'\D'), '');

String canonicalPhone(String input) {
  final d = digitsOnly(input);
  if (d.length >= 9) {
    return d.substring(d.length - 9);
  }
  return d;
}

bool isAdminCredentials(String name, String phone) {
  return name.trim().toLowerCase() == kAdminName &&
      canonicalPhone(phone) == kAdminCanonicalPhone;
}

String referralCodeForPhone(String phone) {
  final d = canonicalPhone(phone);
  return d.isNotEmpty ? 'PVX$d' : 'PVXUSER';
}

String buildReferralLink(String baseTemplate, String userPhone) {
  final code = referralCodeForPhone(userPhone);
  final clean = baseTemplate.trim();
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

String? extractReferralCodeFromInput(String rawInput) {
  final trimmed = rawInput.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri != null && uri.queryParameters['ref'] != null) {
    final code = uri.queryParameters['ref']!.trim().toUpperCase();
    if (code.isNotEmpty) return code;
  }
  final match = RegExp(r'ref=([A-Za-z0-9_-]+)', caseSensitive: false)
      .firstMatch(trimmed);
  if (match != null) {
    return match.group(1)!.trim().toUpperCase();
  }
  if (trimmed.toUpperCase().startsWith('PVX')) {
    return trimmed.toUpperCase();
  }
  final phoneDigits = canonicalPhone(trimmed);
  if (phoneDigits.length >= 7) {
    return 'PVX$phoneDigits';
  }
  return null;
}

class HyphenatedDateFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final rawDigits = digitsOnly(newValue.text);
    final clamped =
        rawDigits.length > 8 ? rawDigits.substring(0, 8) : rawDigits;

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

class FormFieldConfig {
  bool showDob;
  bool showGender;
  bool showEmail;
  bool showCountry;
  bool showCity;
  bool showPostalCode;

  bool showEmploymentStatus;
  bool showEmployer;
  bool showMonthlyIncome;
  bool showEmergencyContact;

  bool showDuration;
  bool showPurpose;
  bool showBankDetails;

  bool showIdType;
  bool showIdUploads;

  bool showAgreement;
  bool showPin;

  String referralBaseLink;
  List<CustomDetailItem> customDetails;

  FormFieldConfig({
    this.showDob = true,
    this.showGender = true,
    this.showEmail = true,
    this.showCountry = true,
    this.showCity = true,
    this.showPostalCode = true,
    this.showEmploymentStatus = true,
    this.showEmployer = true,
    this.showMonthlyIncome = true,
    this.showEmergencyContact = true,
    this.showDuration = true,
    this.showPurpose = true,
    this.showBankDetails = true,
    this.showIdType = true,
    this.showIdUploads = true,
    this.showAgreement = true,
    this.showPin = true,
    this.referralBaseLink = 'https://payvexloan.app/join?ref={code}',
    List<CustomDetailItem>? customDetails,
  }) : customDetails = customDetails ?? [];

  Map<String, dynamic> toJson() => {
        'showDob': showDob,
        'showGender': showGender,
        'showEmail': showEmail,
        'showCountry': showCountry,
        'showCity': showCity,
        'showPostalCode': showPostalCode,
        'showEmploymentStatus': showEmploymentStatus,
        'showEmployer': showEmployer,
        'showMonthlyIncome': showMonthlyIncome,
        'showEmergencyContact': showEmergencyContact,
        'showDuration': showDuration,
        'showPurpose': showPurpose,
        'showBankDetails': showBankDetails,
        'showIdType': showIdType,
        'showIdUploads': showIdUploads,
        'showAgreement': showAgreement,
        'showPin': showPin,
        'referralBaseLink': referralBaseLink,
        'customDetails': customDetails.map((e) => e.toJson()).toList(),
      };

  factory FormFieldConfig.fromJson(Map<String, dynamic> json) {
    final rawCustom = json['customDetails'] as List<dynamic>? ?? [];
    return FormFieldConfig(
      showDob: json['showDob'] as bool? ?? true,
      showGender: json['showGender'] as bool? ?? true,
      showEmail: json['showEmail'] as bool? ?? true,
      showCountry: json['showCountry'] as bool? ?? true,
      showCity: json['showCity'] as bool? ?? true,
      showPostalCode: json['showPostalCode'] as bool? ?? true,
      showEmploymentStatus: json['showEmploymentStatus'] as bool? ?? true,
      showEmployer: json['showEmployer'] as bool? ?? true,
      showMonthlyIncome: json['showMonthlyIncome'] as bool? ?? true,
      showEmergencyContact: json['showEmergencyContact'] as bool? ?? true,
      showDuration: json['showDuration'] as bool? ?? true,
      showPurpose: json['showPurpose'] as bool? ?? true,
      showBankDetails: json['showBankDetails'] as bool? ?? true,
      showIdType: json['showIdType'] as bool? ?? true,
      showIdUploads: json['showIdUploads'] as bool? ?? true,
      showAgreement: json['showAgreement'] as bool? ?? true,
      showPin: json['showPin'] as bool? ?? true,
      referralBaseLink: (json['referralBaseLink'] as String?)?.trim().isNotEmpty ==
              true
          ? (json['referralBaseLink'] as String).trim()
          : 'https://payvexloan.app/join?ref={code}',
      customDetails: rawCustom
          .map((e) => CustomDetailItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

enum ApprovalStatus {
  unverifiedPending,
  submittedPendingReview,
  approved,
  rejected,
}

class UserAccount {
  final String fullName;
  final String phoneNumber;
  final String password;
  String? profileImagePath;
  bool isAdmin;
  ApprovalStatus status;
  String? referredByCode;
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

  // Step 1
  final String fullName;
  final String dateOfBirth;
  final String gender;
  final String phoneNumber;
  final String email;
  final String country;
  final String city;
  final String postalCode;

  // Step 2
  final String employmentStatus;
  final String employerOrBusiness;
  final String monthlyIncome;
  final String emergencyContactName;
  final String emergencyContactPhone;
  final String relationship;

  // Step 3
  final double loanAmountUsd;
  final int durationDays;
  final String loanPurpose;
  final String bankCountry;
  final String bankName;
  final String accountHolderName;
  final String accountNumberOrIban;
  final String swiftOrRouting;

  // Step 4
  final String idType;
  final String frontIdFileName;
  final String backIdFileName;
  final String selfieFileName;

  // Step 5
  final bool agreementAccepted;
  final String pinCode;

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
        'extraDetails': extraDetails,
        'status': status.name,
      };

  factory LoanApplicationRecord.fromJson(Map<String, dynamic> json) {
    final appId = json['applicationId'] as String? ?? '';
    final parsedIdMs = int.tryParse(appId.replaceFirst('PVX-', '')) ?? 0;
    final rawExtra = json['extraDetails'] as Map<String, dynamic>? ?? {};
    final parsedExtra = rawExtra.map(
      (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
    );
    return LoanApplicationRecord(
      applicationId: appId,
      submittedAtMs: (json['submittedAtMs'] as num?)?.toInt() ?? parsedIdMs,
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
      extraDetails: parsedExtra,
      status: ApprovalStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => ApprovalStatus.submittedPendingReview,
      ),
    );
  }
}

class CloudSyncService {
  static bool get isConfigured =>
      kSupabaseUrl.trim().isNotEmpty && kSupabaseAnonKey.trim().isNotEmpty;

  static Future<String?> _sendJsonRequest({
    required String method,
    required Uri uri,
    Map<String, dynamic>? body,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.openUrl(method, uri);
      req.headers.set('apikey', kSupabaseAnonKey);
      req.headers.set('Authorization', 'Bearer $kSupabaseAnonKey');
      req.headers.set('Content-Type', 'application/json');
      if (method == 'POST') {
        req.headers.set('Prefer', 'resolution=merge-duplicates');
      }
      if (body != null) {
        req.write(jsonEncode(body));
      }
      final resp = await req.close().timeout(const Duration(seconds: 8));
      final text = await resp.transform(utf8.decoder).join();
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return text;
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<FormFieldConfig?> fetchRemoteConfig() async {
    if (!isConfigured) return null;
    final uri = Uri.parse(
      '$kSupabaseUrl/rest/v1/$kSupabaseConfigTable?id=eq.global&select=config_json',
    );
    final raw = await _sendJsonRequest(method: 'GET', uri: uri);
    if (raw == null || raw.isEmpty) return null;
    try {
      final rows = jsonDecode(raw) as List<dynamic>;
      if (rows.isNotEmpty) {
        final map = rows.first['config_json'] as Map<String, dynamic>?;
        if (map != null) return FormFieldConfig.fromJson(map);
      }
    } catch (_) {}
    return null;
  }

  static Future<void> pushRemoteConfig(FormFieldConfig config) async {
    if (!isConfigured) return;
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/$kSupabaseConfigTable');
    await _sendJsonRequest(
      method: 'POST',
      uri: uri,
      body: {
        'id': 'global',
        'config_json': config.toJson(),
      },
    );
  }

  static Future<List<LoanApplicationRecord>?> fetchRemoteApplications() async {
    if (!isConfigured) return null;
    final uri = Uri.parse(
      '$kSupabaseUrl/rest/v1/$kSupabaseAppsTable?select=payload&order=submitted_at_ms.desc',
    );
    final raw = await _sendJsonRequest(method: 'GET', uri: uri);
    if (raw == null || raw.isEmpty) return null;
    try {
      final rows = jsonDecode(raw) as List<dynamic>;
      final apps = rows
          .map((r) => LoanApplicationRecord.fromJson(
              (r as Map<String, dynamic>)['payload'] as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => b.submittedAtMs.compareTo(a.submittedAtMs));
      return apps;
    } catch (_) {}
    return null;
  }

  static Future<void> upsertRemoteApplication(
      LoanApplicationRecord record) async {
    if (!isConfigured) return;
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/$kSupabaseAppsTable');
    await _sendJsonRequest(
      method: 'POST',
      uri: uri,
      body: {
        'application_id': record.applicationId,
        'submitted_at_ms': record.submittedAtMs,
        'payload': record.toJson(),
      },
    );
  }
}

class LoanStore {
  static Future<List<LoanApplicationRecord>> loadApplications() async {
    final prefs = await SharedPreferences.getInstance();
    final remote = await CloudSyncService.fetchRemoteApplications();
    if (remote != null) {
      await prefs.setString(
        kStorageAppsKey,
        jsonEncode(remote.map((e) => e.toJson()).toList()),
      );
      return remote;
    }
    final raw = prefs.getString(kStorageAppsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    final list = decoded
        .map((item) =>
            LoanApplicationRecord.fromJson(item as Map<String, dynamic>))
        .toList();
    list.sort((a, b) => b.submittedAtMs.compareTo(a.submittedAtMs));
    return list;
  }

  static Future<void> saveApplications(
    List<LoanApplicationRecord> apps, {
    LoanApplicationRecord? changedRecord,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(apps.map((e) => e.toJson()).toList());
    await prefs.setString(kStorageAppsKey, encoded);
    if (changedRecord != null) {
      await CloudSyncService.upsertRemoteApplication(changedRecord);
    }
  }

  static Future<List<UserAccount>> loadAllUsers() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kStorageUsersKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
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

    final allUsers = await loadAllUsers();
    final idx = allUsers.indexWhere(
      (u) => canonicalPhone(u.phoneNumber) == canonicalPhone(user.phoneNumber),
    );
    if (idx >= 0) {
      allUsers[idx] = user;
    } else {
      allUsers.add(user);
    }
    await saveAllUsers(allUsers);
  }

  static Future<UserAccount?> creditReferrerByCode(String? refCode) async {
    if (refCode == null || refCode.trim().isEmpty) return null;
    final normalizedCode = refCode.trim().toUpperCase();
    final allUsers = await loadAllUsers();
    final activeUser = await loadUser();

    UserAccount? creditedUser;
    for (int i = 0; i < allUsers.length; i++) {
      final u = allUsers[i];
      if (referralCodeForPhone(u.phoneNumber).toUpperCase() ==
          normalizedCode) {
        u.successfulReferrals += 1;
        u.referralEarningsUsd += kReferralBonusUsd;
        allUsers[i] = u;
        creditedUser = u;
        if (activeUser != null &&
            canonicalPhone(activeUser.phoneNumber) ==
                canonicalPhone(u.phoneNumber)) {
          activeUser.successfulReferrals = u.successfulReferrals;
          activeUser.referralEarningsUsd = u.referralEarningsUsd;
          await saveUser(activeUser);
        }
        break;
      }
    }

    if (creditedUser != null) {
      await saveAllUsers(allUsers);
    }
    return creditedUser;
  }

  static Future<FormFieldConfig> loadFormConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final remote = await CloudSyncService.fetchRemoteConfig();
    if (remote != null) {
      await prefs.setString(kStorageFormConfigKey, jsonEncode(remote.toJson()));
      await prefs.setString(
        kStorageCustomDetailsKey,
        jsonEncode(remote.customDetails.map((e) => e.toJson()).toList()),
      );
      return remote;
    }
    final raw = prefs.getString(kStorageFormConfigKey);
    List<CustomDetailItem> extraList = [];
    final rawExtra = prefs.getString(kStorageCustomDetailsKey);
    if (rawExtra != null && rawExtra.isNotEmpty) {
      extraList = (jsonDecode(rawExtra) as List<dynamic>)
          .map((e) => CustomDetailItem.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (raw == null || raw.isEmpty) {
      return FormFieldConfig(customDetails: extraList);
    }
    final cfg =
        FormFieldConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    if (cfg.customDetails.isEmpty && extraList.isNotEmpty) {
      cfg.customDetails = extraList;
    }
    return cfg;
  }

  static Future<void> saveFormConfig(FormFieldConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kStorageFormConfigKey, jsonEncode(config.toJson()));
    await prefs.setString(
      kStorageCustomDetailsKey,
      jsonEncode(config.customDetails.map((e) => e.toJson()).toList()),
    );
    await CloudSyncService.pushRemoteConfig(config);
  }
}

String statusLabel(ApprovalStatus status) {
  switch (status) {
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

Color statusColor(ApprovalStatus status) {
  switch (status) {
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
      home: const AccountAuthScreen(),
    );
  }
}

class AccountAuthScreen extends StatefulWidget {
  const AccountAuthScreen({super.key});

  @override
  State<AccountAuthScreen> createState() => _AccountAuthScreenState();
}

class _AccountAuthScreenState extends State<AccountAuthScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _referralInputController = TextEditingController();

  List<LoanApplicationRecord> _applications = [];
  List<UserAccount> _allUsers = [];
  FormFieldConfig _formConfig = FormFieldConfig();
  UserAccount? _lastUser;
  bool _isLoginMode = false;
  bool _loading = true;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _initState();
  }

  Future<void> _initState() async {
    final apps = await LoanStore.loadApplications();
    final users = await LoanStore.loadAllUsers();
    final lastUser = await LoanStore.loadUser();
    final cfg = await LoanStore.loadFormConfig();
    if (!mounted) return;
    setState(() {
      _applications = apps;
      _allUsers = users;
      _formConfig = cfg;
      _lastUser = lastUser;
      _isLoginMode = lastUser != null && lastUser.password.isNotEmpty;
      if (_isLoginMode && lastUser != null) {
        _nameController.text = lastUser.fullName;
        _phoneController.text = lastUser.phoneNumber;
      } else {
        _nameController.clear();
        _phoneController.clear();
      }
      _passwordController.clear();
      _errorText = null;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _referralInputController.dispose();
    super.dispose();
  }

  bool get _formReady =>
      _nameController.text.trim().isNotEmpty &&
      digitsOnly(_phoneController.text).length >= 7 &&
      _passwordController.text.trim().length >= 4;

  Future<void> _handleSubmit() async {
    if (!_formReady) return;
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final password = _passwordController.text.trim();

    if (_isLoginMode) {
      if (isAdminCredentials(name, phone)) {
        final existingAdmin = _allUsers.cast<UserAccount?>().firstWhere(
              (u) => u != null && isAdminCredentials(u.fullName, u.phoneNumber),
              orElse: () => null,
            );
        final adminUser = UserAccount(
          fullName: existingAdmin?.fullName.trim().isNotEmpty == true
              ? existingAdmin!.fullName
              : name,
          phoneNumber: existingAdmin?.phoneNumber.trim().isNotEmpty == true
              ? existingAdmin!.phoneNumber
              : phone,
          password: password,
          profileImagePath: existingAdmin?.profileImagePath,
          isAdmin: true,
          status: ApprovalStatus.approved,
          referredByCode: existingAdmin?.referredByCode,
          successfulReferrals: existingAdmin?.successfulReferrals ?? 0,
          referralEarningsUsd: existingAdmin?.referralEarningsUsd ?? 0.0,
        );
        setState(() => _errorText = null);
        await LoanStore.saveUser(adminUser);
        if (!mounted) return;
        await _openDashboard(adminUser);
        return;
      }

      UserAccount? matchedUser;
      for (final u in _allUsers) {
        if (canonicalPhone(u.phoneNumber) == canonicalPhone(phone) &&
            u.fullName.trim().toLowerCase() == name.toLowerCase() &&
            u.password == password) {
          matchedUser = u;
          break;
        }
      }

      if (matchedUser == null &&
          _lastUser != null &&
          canonicalPhone(_lastUser!.phoneNumber) == canonicalPhone(phone) &&
          _lastUser!.fullName.trim().toLowerCase() == name.toLowerCase() &&
          _lastUser!.password == password) {
        matchedUser = _lastUser;
      }

      if (matchedUser == null) {
        setState(() {
          _errorText = 'Invalid name, phone number, or password.';
        });
        return;
      }

      matchedUser.isAdmin = isAdminCredentials(name, phone);
      setState(() => _errorText = null);
      await LoanStore.saveUser(matchedUser);
      if (!mounted) return;
      await _openDashboard(matchedUser);
      return;
    }

    // Create Account mode
    final alreadyExists = _allUsers.any(
      (u) => canonicalPhone(u.phoneNumber) == canonicalPhone(phone),
    );
    if (alreadyExists) {
      setState(() {
        _errorText =
            'Account with this phone number already exists. Switch to Login.';
      });
      return;
    }

    final existingApps = _applications
        .where((a) => canonicalPhone(a.accountPhone) == canonicalPhone(phone))
        .toList();

    final parsedRefCode =
        extractReferralCodeFromInput(_referralInputController.text);
    final ownCode = referralCodeForPhone(phone);
    final validRefCode =
        (parsedRefCode != null && parsedRefCode != ownCode) ? parsedRefCode : null;

    final createdUser = UserAccount(
      fullName: name,
      phoneNumber: phone,
      password: password,
      isAdmin: isAdminCredentials(name, phone),
      status: existingApps.isNotEmpty
          ? existingApps.first.status
          : ApprovalStatus.unverifiedPending,
      referredByCode: validRefCode,
    );

    setState(() => _errorText = null);
    await LoanStore.saveUser(createdUser);
    if (validRefCode != null) {
      await LoanStore.creditReferrerByCode(validRefCode);
    }

    if (!mounted) return;
    await _openDashboard(createdUser);
  }

  Future<void> _openDashboard(UserAccount activeUser) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UserDashboardScreen(
          user: activeUser,
          applications: _applications,
          formConfig: _formConfig,
          onUserUpdated: (updated) async {
            await LoanStore.saveUser(updated);
            if (mounted) setState(() => _lastUser = updated);
          },
          onConfigChanged: (updatedCfg) async {
            setState(() => _formConfig = updatedCfg);
            await LoanStore.saveFormConfig(updatedCfg);
          },
          onApplicationSubmitted: (record) async {
            setState(() {
              _applications.insert(0, record);
              if (!activeUser.isAdmin) {
                activeUser.status = ApprovalStatus.submittedPendingReview;
              }
            });
            await LoanStore.saveApplications(
              _applications,
              changedRecord: record,
            );
            await LoanStore.saveUser(activeUser);
          },
          onLogout: () async {
            setState(() {
              _passwordController.clear();
              _errorText = null;
            });
          },
        ),
      ),
    );
    await _initState();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: kNavy)),
      );
    }

    return Scaffold(
      appBar: const PayvexHeader(
        title: 'PAYVEX LOAN',
        showBack: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
          width: double.infinity,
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
                        onTap: () {
                          setState(() {
                            _isLoginMode = false;
                            _errorText = null;
                            _nameController.clear();
                            _phoneController.clear();
                            _passwordController.clear();
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: !_isLoginMode ? kNavy : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Create Account',
                            style: TextStyle(
                              color: !_isLoginMode ? Colors.white : kNavy,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _isLoginMode = true;
                            _errorText = null;
                            if (_lastUser != null) {
                              _nameController.text = _lastUser!.fullName;
                              _phoneController.text = _lastUser!.phoneNumber;
                            }
                            _passwordController.clear();
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _isLoginMode ? kNavy : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Login',
                            style: TextStyle(
                              color: _isLoginMode ? Colors.white : kNavy,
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
                _isLoginMode ? 'Login' : 'Create Account',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: kNavy,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _isLoginMode
                    ? 'Enter your name, phone number, and password to login.'
                    : 'Create your account with your name, phone number, and password.',
                style: const TextStyle(color: Colors.black54, fontSize: 13),
              ),
              const SizedBox(height: 16),
              const Text(
                'Name',
                style: TextStyle(fontWeight: FontWeight.w600, color: kNavy),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() => _errorText = null),
                decoration: payvexInputDecoration('Enter your name'),
              ),
              const SizedBox(height: 14),
              const Text(
                'Phone Number',
                style: TextStyle(fontWeight: FontWeight.w600, color: kNavy),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() => _errorText = null),
                decoration: payvexInputDecoration('e.g. +254 712 345 678'),
              ),
              const SizedBox(height: 14),
              const Text(
                'Password',
                style: TextStyle(fontWeight: FontWeight.w600, color: kNavy),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _passwordController,
                obscureText: true,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() => _errorText = null),
                decoration: payvexInputDecoration('Enter your password'),
              ),
              if (!_isLoginMode) ...[
                const SizedBox(height: 14),
                const Text(
                  'Referral Link or Code (Optional)',
                  style: TextStyle(fontWeight: FontWeight.w600, color: kNavy),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _referralInputController,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() => _errorText = null),
                  decoration: payvexInputDecoration(
                      'Paste referral link or code (e.g. PVX712345678)'),
                ),
              ],
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorText!,
                  style: const TextStyle(
                      color: Colors.red, fontWeight: FontWeight.w600),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _formReady ? _handleSubmit : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kGreen,
                    disabledBackgroundColor: Colors.grey.shade300,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    _isLoginMode ? 'Login' : 'Create Account',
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

class UserDashboardScreen extends StatefulWidget {
  final UserAccount user;
  final List<LoanApplicationRecord> applications;
  final FormFieldConfig formConfig;
  final Future<void> Function(UserAccount) onUserUpdated;
  final Future<void> Function(FormFieldConfig) onConfigChanged;
  final Future<void> Function(LoanApplicationRecord) onApplicationSubmitted;
  final Future<void> Function() onLogout;

  const UserDashboardScreen({
    super.key,
    required this.user,
    required this.applications,
    required this.formConfig,
    required this.onUserUpdated,
    required this.onConfigChanged,
    required this.onApplicationSubmitted,
    required this.onLogout,
  });

  @override
  State<UserDashboardScreen> createState() => _UserDashboardScreenState();
}

class _UserDashboardScreenState extends State<UserDashboardScreen> {
  int _navIndex = 0; // 0 = Home, 1 = Loans, 2 = Referral, 3 = Profile
  Timer? _syncTimer;
  String? _generatedLinkOverride;

  @override
  void initState() {
    super.initState();
    _refreshLiveState();
    _syncTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      _refreshLiveState();
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshLiveState() async {
    final latestCfg = await LoanStore.loadFormConfig();
    final latestApps = await LoanStore.loadApplications();
    final freshUser = await LoanStore.loadUser();
    if (!mounted) return;
    setState(() {
      if (freshUser != null &&
          canonicalPhone(freshUser.phoneNumber) ==
              canonicalPhone(widget.user.phoneNumber)) {
        widget.user.successfulReferrals = freshUser.successfulReferrals;
        widget.user.referralEarningsUsd = freshUser.referralEarningsUsd;
        widget.user.profileImagePath = freshUser.profileImagePath;
      }

      widget.formConfig
        ..showDob = latestCfg.showDob
        ..showGender = latestCfg.showGender
        ..showEmail = latestCfg.showEmail
        ..showCountry = latestCfg.showCountry
        ..showCity = latestCfg.showCity
        ..showPostalCode = latestCfg.showPostalCode
        ..showEmploymentStatus = latestCfg.showEmploymentStatus
        ..showEmployer = latestCfg.showEmployer
        ..showMonthlyIncome = latestCfg.showMonthlyIncome
        ..showEmergencyContact = latestCfg.showEmergencyContact
        ..showDuration = latestCfg.showDuration
        ..showPurpose = latestCfg.showPurpose
        ..showBankDetails = latestCfg.showBankDetails
        ..showIdType = latestCfg.showIdType
        ..showIdUploads = latestCfg.showIdUploads
        ..showAgreement = latestCfg.showAgreement
        ..showPin = latestCfg.showPin
        ..referralBaseLink = latestCfg.referralBaseLink
        ..customDetails = latestCfg.customDetails;

      widget.applications
        ..clear()
        ..addAll(latestApps);
    });
  }

  ApprovalStatus get _effectiveStatus {
    final matching = widget.applications
        .where(
          (a) =>
              canonicalPhone(a.accountPhone) ==
              canonicalPhone(widget.user.phoneNumber),
        )
        .toList();
    if (matching.isNotEmpty) {
      return matching.first.status;
    }
    return widget.user.status;
  }

  Future<void> _pickProfileImageFromGallery() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.image);
    final path = res?.files.single.path;
    if (path != null && path.isNotEmpty) {
      setState(() {
        widget.user.profileImagePath = path;
      });
      await widget.onUserUpdated(widget.user);
    }
  }

  Widget _buildAvatar({double radius = 24}) {
    final path = widget.user.profileImagePath;
    final hasFile = path != null && path.isNotEmpty && File(path).existsSync();
    return GestureDetector(
      onTap: _pickProfileImageFromGallery,
      child: CircleAvatar(
        radius: radius,
        backgroundColor: Colors.white.withOpacity(0.18),
        backgroundImage: hasFile ? FileImage(File(path)) : null,
        child: !hasFile
            ? Icon(Icons.add_a_photo, color: Colors.white, size: radius * 0.85)
            : null,
      ),
    );
  }

  String get _activeReferralLink =>
      _generatedLinkOverride ??
      buildReferralLink(
        widget.formConfig.referralBaseLink,
        widget.user.phoneNumber,
      );

  @override
  Widget build(BuildContext context) {
    final status = _effectiveStatus;
    final isApproved = status == ApprovalStatus.approved;
    final userApps = widget.applications
        .where(
          (a) =>
              canonicalPhone(a.accountPhone) ==
              canonicalPhone(widget.user.phoneNumber),
        )
        .toList();

    return Scaffold(
      appBar: const PayvexHeader(title: 'PAYVEX LOAN', showBack: true),
      body: _navIndex == 0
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
                            _buildAvatar(radius: 26),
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
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isApproved
                                    ? kGreen.withOpacity(0.22)
                                    : Colors.white.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                statusLabel(status),
                                style: TextStyle(
                                  color: statusColor(status),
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
                        if (widget.user.referralEarningsUsd > 0) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Includes +\$${widget.user.referralEarningsUsd.toStringAsFixed(2)} from ${widget.user.successfulReferrals} referral(s)',
                            style: const TextStyle(
                              color: kGreen,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Quick Services',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: kNavy,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final latestConfig = await LoanStore.loadFormConfig();
                        if (!context.mounted) return;
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => LoanWizardScreen(
                              user: widget.user,
                              formConfig: latestConfig,
                              onSubmit: (record) async {
                                await widget.onApplicationSubmitted(record);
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
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          : _navIndex == 1
              ? userApps.isEmpty
                  ? const Center(
                      child: Text('No loan applications submitted yet.'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: userApps.length,
                      itemBuilder: (context, idx) {
                        final item = userApps[idx];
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
                              'Bank: ${item.bankName} • ${item.durationDays} days',
                            ),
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
              : _navIndex == 2
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: kBorderGray),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Referral Program',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: kNavy,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Generate your referral link and get +\$${kReferralBonusUsd.toStringAsFixed(2)} USD added to your amount whenever someone creates an account using your link.',
                              style: const TextStyle(
                                color: Colors.black54,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: kBgLight,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: kBorderGray),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Your Code: ${referralCodeForPhone(widget.user.phoneNumber)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: kNavy,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  SelectableText(
                                    _activeReferralLink,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: kNavy,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 46,
                                    child: OutlinedButton.icon(
                                      onPressed: () {
                                        setState(() {
                                          _generatedLinkOverride =
                                              buildReferralLink(
                                            widget.formConfig.referralBaseLink,
                                            widget.user.phoneNumber,
                                          );
                                        });
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content:
                                                Text('Referral link generated.'),
                                          ),
                                        );
                                      },
                                      icon: const Icon(Icons.link, color: kNavy),
                                      label: const Text(
                                        'Generate Link',
                                        style: TextStyle(
                                          color: kNavy,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(color: kNavy),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SizedBox(
                                    height: 46,
                                    child: ElevatedButton.icon(
                                      onPressed: () async {
                                        await Clipboard.setData(
                                          ClipboardData(
                                              text: _activeReferralLink),
                                        );
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content:
                                                Text('Referral link copied.'),
                                          ),
                                        );
                                      },
                                      icon: const Icon(Icons.copy,
                                          color: Colors.white),
                                      label: const Text(
                                        'Copy Link',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: kGreen,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: kBgLight,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Successful Referrals',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.black54,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${widget.user.successfulReferrals}',
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                            color: kNavy,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: kBgLight,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Bonus Added',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.black54,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '+\$${widget.user.referralEarningsUsd.toStringAsFixed(2)}',
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                            color: kGreen,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Card(
                            color: Colors.white,
                            child: ListTile(
                              leading: _buildAvatar(radius: 22),
                              title: Text(
                                widget.user.fullName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(widget.user.phoneNumber),
                              trailing: Text(
                                statusLabel(status),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: isApproved
                                      ? kGreen
                                      : status == ApprovalStatus.rejected
                                          ? Colors.red
                                          : Colors.amber.shade800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: OutlinedButton.icon(
                              onPressed: _pickProfileImageFromGallery,
                              icon: const Icon(Icons.photo_library,
                                  color: kNavy),
                              label: const Text(
                                'Upload Profile Picture from Gallery',
                                style: TextStyle(
                                  color: kNavy,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: kNavy),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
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
                                  final latestApps =
                                      await LoanStore.loadApplications();
                                  final latestCfg =
                                      await LoanStore.loadFormConfig();
                                  if (!context.mounted) return;
                                  setState(() {
                                    widget.applications
                                      ..clear()
                                      ..addAll(latestApps);
                                  });
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => AdminDashboardScreen(
                                        applications: widget.applications,
                                        formConfig: latestCfg,
                                        onConfigChanged: widget.onConfigChanged,
                                        onDecisionChanged: (updatedApp) async {
                                          if (mounted) setState(() {});
                                          await LoanStore.saveApplications(
                                            widget.applications,
                                            changedRecord: updatedApp,
                                          );
                                        },
                                      ),
                                    ),
                                  );
                                  await _refreshLiveState();
                                },
                                icon: const Icon(Icons.admin_panel_settings,
                                    color: Colors.white),
                                label: const Text(
                                  'Admin Dashboard',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: kNavy,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await widget.onLogout();
                                if (!context.mounted) return;
                                Navigator.pop(context);
                              },
                              icon: const Icon(Icons.logout, color: Colors.red),
                              label: const Text(
                                'Log Out',
                                style: TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Colors.red),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _navIndex,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: kNavy,
        onTap: (i) {
          setState(() => _navIndex = i);
          _refreshLiveState();
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.description), label: 'Loans'),
          BottomNavigationBarItem(
              icon: Icon(Icons.card_giftcard), label: 'Referral'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class LoanWizardScreen extends StatefulWidget {
  final UserAccount user;
  final FormFieldConfig formConfig;
  final Future<void> Function(LoanApplicationRecord) onSubmit;

  const LoanWizardScreen({
    super.key,
    required this.user,
    required this.formConfig,
    required this.onSubmit,
  });

  @override
  State<LoanWizardScreen> createState() => _LoanWizardScreenState();
}

class _LoanWizardScreenState extends State<LoanWizardScreen> {
  int _step = 0; // 0..4 => Step 1..Step 5
  bool _submitting = false;
  String? _stepValidationMessage;

  FormFieldConfig get _cfg => widget.formConfig;

  double get _maxLoanLimit => widget.user.availableLimitUsd;

  late final TextEditingController _fullNameCtrl =
      TextEditingController(text: widget.user.fullName);
  late final TextEditingController _phoneCtrl =
      TextEditingController(text: widget.user.phoneNumber);
  final TextEditingController _dobCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _countryCtrl = TextEditingController();
  final TextEditingController _cityCtrl = TextEditingController();
  final TextEditingController _postalCtrl = TextEditingController();
  String? _gender;

  String? _employmentStatus;
  final TextEditingController _employerCtrl = TextEditingController();
  final TextEditingController _incomeCtrl = TextEditingController();
  final TextEditingController _emergencyNameCtrl = TextEditingController();
  final TextEditingController _emergencyPhoneCtrl = TextEditingController();
  final TextEditingController _relationshipCtrl = TextEditingController();

  late double _loanAmount = _maxLoanLimit >= 100 ? 100 : _maxLoanLimit;
  int _durationDays = 30;
  final TextEditingController _purposeCtrl = TextEditingController();
  final TextEditingController _bankCountryCtrl = TextEditingController();
  final TextEditingController _bankNameCtrl = TextEditingController();
  final TextEditingController _holderNameCtrl = TextEditingController();
  final TextEditingController _accountNumberCtrl = TextEditingController();
  final TextEditingController _swiftRoutingCtrl = TextEditingController();

  String? _idType;
  String? _frontIdName;
  String? _backIdName;
  String? _selfieName;

  bool _agreementAccepted = false;
  final TextEditingController _pinCtrl = TextEditingController();

  final Map<String, TextEditingController> _extraControllers = {};

  @override
  void initState() {
    super.initState();
    _syncCustomControllers();
    _pullLatestConfig();
  }

  void _syncCustomControllers() {
    for (final item in _cfg.customDetails) {
      if (item.enabled && !_extraControllers.containsKey(item.id)) {
        _extraControllers[item.id] = TextEditingController(text: item.value);
      }
    }
  }

  Future<void> _pullLatestConfig() async {
    final latest = await LoanStore.loadFormConfig();
    if (!mounted) return;
    setState(() {
      _cfg
        ..showDob = latest.showDob
        ..showGender = latest.showGender
        ..showEmail = latest.showEmail
        ..showCountry = latest.showCountry
        ..showCity = latest.showCity
        ..showPostalCode = latest.showPostalCode
        ..showEmploymentStatus = latest.showEmploymentStatus
        ..showEmployer = latest.showEmployer
        ..showMonthlyIncome = latest.showMonthlyIncome
        ..showEmergencyContact = latest.showEmergencyContact
        ..showDuration = latest.showDuration
        ..showPurpose = latest.showPurpose
        ..showBankDetails = latest.showBankDetails
        ..showIdType = latest.showIdType
        ..showIdUploads = latest.showIdUploads
        ..showAgreement = latest.showAgreement
        ..showPin = latest.showPin
        ..referralBaseLink = latest.referralBaseLink
        ..customDetails = latest.customDetails;
      _syncCustomControllers();
    });
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _phoneCtrl.dispose();
    _dobCtrl.dispose();
    _emailCtrl.dispose();
    _countryCtrl.dispose();
    _cityCtrl.dispose();
    _postalCtrl.dispose();
    _employerCtrl.dispose();
    _incomeCtrl.dispose();
    _emergencyNameCtrl.dispose();
    _emergencyPhoneCtrl.dispose();
    _relationshipCtrl.dispose();
    _purposeCtrl.dispose();
    _bankCountryCtrl.dispose();
    _bankNameCtrl.dispose();
    _holderNameCtrl.dispose();
    _accountNumberCtrl.dispose();
    _swiftRoutingCtrl.dispose();
    _pinCtrl.dispose();
    for (final c in _extraControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _validDob {
    if (!_cfg.showDob) return true;
    final raw = digitsOnly(_dobCtrl.text);
    if (raw.length != 8) return false;
    final year = int.tryParse(raw.substring(0, 4)) ?? 0;
    final month = int.tryParse(raw.substring(4, 6)) ?? 0;
    final day = int.tryParse(raw.substring(6, 8)) ?? 0;
    return year >= 1920 &&
        year <= DateTime.now().year &&
        month >= 1 &&
        month <= 12 &&
        day >= 1 &&
        day <= 31;
  }

  String get _normalizedDob {
    final raw = digitsOnly(_dobCtrl.text);
    if (raw.length == 8) {
      return '${raw.substring(0, 4)}-${raw.substring(4, 6)}-${raw.substring(6, 8)}';
    }
    return _dobCtrl.text.trim();
  }

  bool get _validEmail {
    if (!_cfg.showEmail) return true;
    final email = _emailCtrl.text.trim();
    return email.contains('@') && email.contains('.');
  }

  bool get _validCountry {
    if (!_cfg.showCountry) return true;
    final text = _countryCtrl.text.trim();
    return text.length >= 2 && RegExp(r'^[a-zA-Z\s]+$').hasMatch(text);
  }

  String? _checkCurrentStepError() {
    if (_step == 0) {
      if (_fullNameCtrl.text.trim().isEmpty) {
        return 'Enter your full name.';
      }
      if (!_validDob) {
        return 'Enter Date of Birth as YYYY-MM-DD (e.g. 1998-05-20).';
      }
      if (_cfg.showGender && _gender == null) {
        return 'Select your gender.';
      }
      if (digitsOnly(_phoneCtrl.text).length < 7) {
        return 'Enter a valid phone number.';
      }
      if (!_validEmail) {
        return 'Enter a valid email address (e.g. name@example.com).';
      }
      if (!_validCountry) {
        return 'Enter a valid country name (e.g. Kenya).';
      }
      if (_cfg.showCity && _cityCtrl.text.trim().isEmpty) {
        return 'Enter your city.';
      }
      if (_cfg.showPostalCode && _postalCtrl.text.trim().isEmpty) {
        return 'Enter your postal code.';
      }
      return null;
    }

    if (_step == 1) {
      if (_cfg.showEmploymentStatus && _employmentStatus == null) {
        return 'Select your employment status.';
      }
      if (_cfg.showEmployer && _employerCtrl.text.trim().isEmpty) {
        return 'Enter your employer or business name.';
      }
      if (_cfg.showMonthlyIncome &&
          (double.tryParse(_incomeCtrl.text.trim()) ?? 0) <= 0) {
        return 'Enter a valid monthly income amount.';
      }
      if (_cfg.showEmergencyContact) {
        if (_emergencyNameCtrl.text.trim().isEmpty) {
          return 'Enter emergency contact name.';
        }
        if (digitsOnly(_emergencyPhoneCtrl.text).length < 7) {
          return 'Enter a valid emergency contact phone.';
        }
        if (_relationshipCtrl.text.trim().isEmpty) {
          return 'Enter relationship with emergency contact.';
        }
      }
      return null;
    }

    if (_step == 2) {
      if (_loanAmount <= 0 || _loanAmount > _maxLoanLimit) {
        return 'Loan amount must be between \$50 and \$${_maxLoanLimit.toStringAsFixed(2)}.';
      }
      if (_cfg.showPurpose && _purposeCtrl.text.trim().isEmpty) {
        return 'Enter the purpose of the loan.';
      }
      if (_cfg.showBankDetails) {
        if (_bankCountryCtrl.text.trim().isEmpty) {
          return 'Enter bank country.';
        }
        if (_bankNameCtrl.text.trim().isEmpty) {
          return 'Enter bank name.';
        }
        if (_holderNameCtrl.text.trim().isEmpty) {
          return 'Enter account holder name.';
        }
        if (_accountNumberCtrl.text.trim().isEmpty) {
          return 'Enter account number or IBAN.';
        }
        if (_swiftRoutingCtrl.text.trim().isEmpty) {
          return 'Enter SWIFT/BIC or Routing number.';
        }
      }
      return null;
    }

    if (_step == 3) {
      if (_cfg.showIdType && _idType == null) {
        return 'Select ID type.';
      }
      if (_cfg.showIdUploads) {
        if (_frontIdName == null ||
            _backIdName == null ||
            _selfieName == null) {
          return 'Upload Front ID, Back ID, and Live Selfie.';
        }
      }
      return null;
    }

    if (_cfg.showAgreement && !_agreementAccepted) {
      return 'Accept the loan agreement to continue.';
    }
    if (_cfg.showPin &&
        (_pinCtrl.text.length != 4 || int.tryParse(_pinCtrl.text) == null)) {
      return 'Enter a 4-digit PIN.';
    }
    return null;
  }

  void _onNextPressed() {
    final err = _checkCurrentStepError();
    if (err != null) {
      setState(() => _stepValidationMessage = err);
      return;
    }
    setState(() {
      _stepValidationMessage = null;
      if (_step < 4) {
        _step++;
      }
    });
  }

  String get _nextButtonLabel {
    switch (_step) {
      case 0:
        return 'Next Step 1';
      case 1:
        return 'Next Step 2';
      case 2:
        return 'Next Step 3';
      case 3:
        return 'Next Step 4';
      default:
        return 'Next Step 5';
    }
  }

  Future<void> _pickFile(ValueChanged<String> onPicked) async {
    final res = await FilePicker.platform.pickFiles(type: FileType.image);
    if (res != null && res.files.single.name.isNotEmpty) {
      setState(() {
        _stepValidationMessage = null;
        onPicked(res.files.single.name);
      });
    }
  }

  Future<void> _submitApplication() async {
    final err = _checkCurrentStepError();
    if (err != null) {
      setState(() => _stepValidationMessage = err);
      return;
    }
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _stepValidationMessage = null;
    });

    final collectedExtra = <String, String>{};
    for (final item in _cfg.customDetails) {
      if (item.enabled) {
        final typed = _extraControllers[item.id]?.text.trim() ?? '';
        collectedExtra[item.title] = typed.isNotEmpty ? typed : item.value;
      }
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final record = LoanApplicationRecord(
      applicationId: 'PVX-$nowMs',
      submittedAtMs: nowMs,
      accountName: widget.user.fullName,
      accountPhone: widget.user.phoneNumber,
      fullName: _fullNameCtrl.text.trim(),
      dateOfBirth: _normalizedDob.isEmpty ? 'N/A' : _normalizedDob,
      gender: _gender ?? 'N/A',
      phoneNumber: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim().isEmpty ? 'N/A' : _emailCtrl.text.trim(),
      country:
          _countryCtrl.text.trim().isEmpty ? 'N/A' : _countryCtrl.text.trim(),
      city: _cityCtrl.text.trim().isEmpty ? 'N/A' : _cityCtrl.text.trim(),
      postalCode:
          _postalCtrl.text.trim().isEmpty ? 'N/A' : _postalCtrl.text.trim(),
      employmentStatus: _employmentStatus ?? 'N/A',
      employerOrBusiness:
          _employerCtrl.text.trim().isEmpty ? 'N/A' : _employerCtrl.text.trim(),
      monthlyIncome:
          _incomeCtrl.text.trim().isEmpty ? '0' : _incomeCtrl.text.trim(),
      emergencyContactName: _emergencyNameCtrl.text.trim().isEmpty
          ? 'N/A'
          : _emergencyNameCtrl.text.trim(),
      emergencyContactPhone: _emergencyPhoneCtrl.text.trim().isEmpty
          ? 'N/A'
          : _emergencyPhoneCtrl.text.trim(),
      relationship: _relationshipCtrl.text.trim().isEmpty
          ? 'N/A'
          : _relationshipCtrl.text.trim(),
      loanAmountUsd: _loanAmount,
      durationDays: _durationDays,
      loanPurpose:
          _purposeCtrl.text.trim().isEmpty ? 'N/A' : _purposeCtrl.text.trim(),
      bankCountry: _bankCountryCtrl.text.trim().isEmpty
          ? 'N/A'
          : _bankCountryCtrl.text.trim(),
      bankName:
          _bankNameCtrl.text.trim().isEmpty ? 'N/A' : _bankNameCtrl.text.trim(),
      accountHolderName: _holderNameCtrl.text.trim().isEmpty
          ? 'N/A'
          : _holderNameCtrl.text.trim(),
      accountNumberOrIban: _accountNumberCtrl.text.trim().isEmpty
          ? 'N/A'
          : _accountNumberCtrl.text.trim(),
      swiftOrRouting: _swiftRoutingCtrl.text.trim().isEmpty
          ? 'N/A'
          : _swiftRoutingCtrl.text.trim(),
      idType: _idType ?? 'N/A',
      frontIdFileName: _frontIdName ?? 'N/A',
      backIdFileName: _backIdName ?? 'N/A',
      selfieFileName: _selfieName ?? 'N/A',
      agreementAccepted: _cfg.showAgreement ? _agreementAccepted : true,
      pinCode: _pinCtrl.text.trim().isEmpty ? 'N/A' : _pinCtrl.text.trim(),
      extraDetails: collectedExtra,
      status: ApprovalStatus.submittedPendingReview,
    );

    await widget.onSubmit(record);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Submitted. Status is now Waiting for approval.')),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PayvexHeader(
        title: 'Step ${_step + 1} of 5',
        showBack: true,
        onBack: () {
          setState(() => _stepValidationMessage = null);
          if (_step > 0) {
            setState(() => _step--);
          } else {
            Navigator.pop(context);
          }
        },
      ),
      body: Column(
        children: [
          LinearProgressIndicator(
            value: (_step + 1) / 5,
            backgroundColor: Colors.grey.shade200,
            color: kGreen,
            minHeight: 5,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildCurrentStepBody(),
                  if (_step == 4 && _cfg.customDetails.any((e) => e.enabled)) ...[
                    const SizedBox(height: 18),
                    const Text(
                      'Additional Details',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: kNavy,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ..._cfg.customDetails.where((e) => e.enabled).map((item) {
                      final ctrl = _extraControllers[item.id];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _fieldLabel(item.title),
                            TextField(
                              controller: ctrl,
                              onChanged: (_) =>
                                  setState(() => _stepValidationMessage = null),
                              decoration: payvexInputDecoration(
                                item.value.isNotEmpty
                                    ? item.value
                                    : 'Enter ${item.title}',
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          _buildBottomActionBar(),
        ],
      ),
    );
  }

  Widget _buildCurrentStepBody() {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Personal & Contact Details',
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold, color: kNavy),
            ),
            const SizedBox(height: 4),
            const Text(
              'Fill in clear personal and contact details.',
              style: TextStyle(color: Colors.black54, fontSize: 13),
            ),
            const SizedBox(height: 14),
            _fieldLabel('Full Name'),
            TextField(
              controller: _fullNameCtrl,
              onChanged: (_) => setState(() => _stepValidationMessage = null),
              decoration: payvexInputDecoration('Enter full name'),
            ),
            const SizedBox(height: 12),
            if (_cfg.showDob) ...[
              _fieldLabel('Date of Birth (YYYY-MM-DD)'),
              TextField(
                controller: _dobCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  HyphenatedDateFormatter(),
                ],
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration:
                    payvexInputDecoration('YYYY-MM-DD (e.g. 1998-05-20)'),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showGender) ...[
              _fieldLabel('Gender'),
              DropdownButtonFormField<String>(
                value: _gender,
                decoration: payvexInputDecoration('Select gender'),
                items: const [
                  DropdownMenuItem(value: 'Male', child: Text('Male')),
                  DropdownMenuItem(value: 'Female', child: Text('Female')),
                  DropdownMenuItem(value: 'Other', child: Text('Other')),
                ],
                onChanged: (v) => setState(() {
                  _gender = v;
                  _stepValidationMessage = null;
                }),
              ),
              const SizedBox(height: 12),
            ],
            _fieldLabel('Phone Number'),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              onChanged: (_) => setState(() => _stepValidationMessage = null),
              decoration: payvexInputDecoration('e.g. +254 712 345 678'),
            ),
            const SizedBox(height: 12),
            if (_cfg.showEmail) ...[
              _fieldLabel('Email Address'),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration: payvexInputDecoration('name@example.com'),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showCountry) ...[
              _fieldLabel('Country'),
              TextField(
                controller: _countryCtrl,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration: payvexInputDecoration('e.g. Kenya'),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showCity) ...[
              _fieldLabel('City'),
              TextField(
                controller: _cityCtrl,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration: payvexInputDecoration('e.g. Nairobi'),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showPostalCode) ...[
              _fieldLabel('Postal Code'),
              TextField(
                controller: _postalCtrl,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration: payvexInputDecoration('e.g. 00100'),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Employment, Income & Emergency Contact',
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold, color: kNavy),
            ),
            const SizedBox(height: 14),
            if (_cfg.showEmploymentStatus) ...[
              _fieldLabel('Employment Status'),
              DropdownButtonFormField<String>(
                value: _employmentStatus,
                decoration: payvexInputDecoration('Select employment status'),
                items: const [
                  DropdownMenuItem(value: 'Employed', child: Text('Employed')),
                  DropdownMenuItem(
                      value: 'Self-Employed', child: Text('Self-Employed')),
                  DropdownMenuItem(
                      value: 'Business Owner', child: Text('Business Owner')),
                ],
                onChanged: (v) => setState(() {
                  _employmentStatus = v;
                  _stepValidationMessage = null;
                }),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showEmployer) ...[
              _fieldLabel('Employer / Business Name'),
              TextField(
                controller: _employerCtrl,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration:
                    payvexInputDecoration('Enter employer or business name'),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showMonthlyIncome) ...[
              _fieldLabel('Monthly Income (USD)'),
              TextField(
                controller: _incomeCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration: payvexInputDecoration('e.g. 1200'),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showEmergencyContact) ...[
              _fieldLabel('Emergency Contact Name'),
              TextField(
                controller: _emergencyNameCtrl,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration:
                    payvexInputDecoration('Full name of emergency contact'),
              ),
              const SizedBox(height: 12),
              _fieldLabel('Emergency Contact Phone'),
              TextField(
                controller: _emergencyPhoneCtrl,
                keyboardType: TextInputType.phone,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration:
                    payvexInputDecoration('Emergency contact phone number'),
              ),
              const SizedBox(height: 12),
              _fieldLabel('Relationship'),
              TextField(
                controller: _relationshipCtrl,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration:
                    payvexInputDecoration('e.g. Spouse, Parent, Sibling'),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Loan Amount & Active Bank Account',
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold, color: kNavy),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _fieldLabel(
                    'Loan Amount (Max \$${_maxLoanLimit.toStringAsFixed(2)})'),
                Text(
                  '\$${_loanAmount.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: kNavy,
                  ),
                ),
              ],
            ),
            Slider(
              value: _loanAmount.clamp(50, _maxLoanLimit),
              min: 50,
              max: _maxLoanLimit > 50 ? _maxLoanLimit : 500,
              divisions: 45,
              activeColor: kGreen,
              onChanged: (v) => setState(() {
                _loanAmount = v;
                _stepValidationMessage = null;
              }),
            ),
            const SizedBox(height: 10),
            if (_cfg.showDuration) ...[
              _fieldLabel('Repayment Duration'),
              DropdownButtonFormField<int>(
                value: _durationDays,
                decoration: payvexInputDecoration('Select duration'),
                items: const [
                  DropdownMenuItem(value: 14, child: Text('14 days')),
                  DropdownMenuItem(value: 30, child: Text('30 days')),
                  DropdownMenuItem(value: 60, child: Text('60 days')),
                  DropdownMenuItem(value: 90, child: Text('90 days')),
                ],
                onChanged: (v) => setState(() {
                  _durationDays = v ?? 30;
                  _stepValidationMessage = null;
                }),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showPurpose) ...[
              _fieldLabel('Loan Purpose'),
              TextField(
                controller: _purposeCtrl,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration:
                    payvexInputDecoration('e.g. Business, Medical, Travel'),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showBankDetails) ...[
              _fieldLabel('Bank Country'),
              TextField(
                controller: _bankCountryCtrl,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration: payvexInputDecoration('Enter bank country'),
              ),
              const SizedBox(height: 12),
              _fieldLabel('Bank Name'),
              TextField(
                controller: _bankNameCtrl,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration: payvexInputDecoration('Enter active bank name'),
              ),
              const SizedBox(height: 12),
              _fieldLabel('Account Holder Name'),
              TextField(
                controller: _holderNameCtrl,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration: payvexInputDecoration('Name as on bank account'),
              ),
              const SizedBox(height: 12),
              _fieldLabel('Account Number or IBAN'),
              TextField(
                controller: _accountNumberCtrl,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration:
                    payvexInputDecoration('Enter account number or IBAN'),
              ),
              const SizedBox(height: 12),
              _fieldLabel('SWIFT / BIC or Routing Number'),
              TextField(
                controller: _swiftRoutingCtrl,
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration: payvexInputDecoration(
                    'Enter SWIFT/BIC or Routing Number'),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ID & Selfie Verification',
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold, color: kNavy),
            ),
            const SizedBox(height: 14),
            if (_cfg.showIdType) ...[
              _fieldLabel('ID Type'),
              DropdownButtonFormField<String>(
                value: _idType,
                decoration: payvexInputDecoration('Select ID type'),
                items: const [
                  DropdownMenuItem(
                      value: 'National ID', child: Text('National ID')),
                  DropdownMenuItem(value: 'Passport', child: Text('Passport')),
                  DropdownMenuItem(
                      value: 'Driver License', child: Text('Driver License')),
                ],
                onChanged: (v) => setState(() {
                  _idType = v;
                  _stepValidationMessage = null;
                }),
              ),
              const SizedBox(height: 14),
            ],
            if (_cfg.showIdUploads) ...[
              _uploadTile(
                title: 'Front ID',
                fileName: _frontIdName,
                onTap: () => _pickFile((name) => _frontIdName = name),
              ),
              const SizedBox(height: 12),
              _uploadTile(
                title: 'Back ID',
                fileName: _backIdName,
                onTap: () => _pickFile((name) => _backIdName = name),
              ),
              const SizedBox(height: 12),
              _uploadTile(
                title: 'Live Selfie',
                fileName: _selfieName,
                onTap: () => _pickFile((name) => _selfieName = name),
              ),
            ],
          ],
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Loan Agreement & 4-Digit PIN',
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold, color: kNavy),
            ),
            const SizedBox(height: 14),
            if (_cfg.showAgreement) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: kBorderGray),
                ),
                child: CheckboxListTile(
                  value: _agreementAccepted,
                  activeColor: kGreen,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (v) => setState(() {
                    _agreementAccepted = v ?? false;
                    _stepValidationMessage = null;
                  }),
                  title: const Text(
                    'I agree to the Payvex Loan Terms & Conditions and authorize review of my application.',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],
            if (_cfg.showPin) ...[
              _fieldLabel('4-Digit PIN'),
              TextField(
                controller: _pinCtrl,
                obscureText: true,
                maxLength: 4,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() => _stepValidationMessage = null),
                decoration: payvexInputDecoration('Enter 4-digit PIN'),
              ),
            ],
          ],
        );
    }
  }

  Widget _buildBottomActionBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.white,
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_stepValidationMessage != null) ...[
            Text(
              _stepValidationMessage!,
              style: const TextStyle(
                color: Colors.red,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (_step < 4)
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _onNextPressed,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(
                  _nextButtonLabel,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            )
          else ...[
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton(
                onPressed: () {
                  setState(() {
                    _stepValidationMessage = null;
                    _step = 4;
                  });
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: kNavy),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(
                  _nextButtonLabel,
                  style: const TextStyle(
                    color: kNavy,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _submitting ? null : _submitApplication,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kGreen,
                  disabledBackgroundColor: Colors.grey.shade300,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Text(
                        'Submit Application',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15),
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w600, color: kNavy),
      ),
    );
  }

  Widget _uploadTile({
    required String title,
    required String? fileName,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kBorderGray),
      ),
      child: Row(
        children: [
          const Icon(Icons.upload_file, color: kNavy),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  fileName ?? 'No file selected',
                  style: TextStyle(
                    fontSize: 12,
                    color: fileName != null ? kGreen : Colors.black54,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: onTap,
            child: Text(fileName == null ? 'Upload' : 'Change'),
          ),
        ],
      ),
    );
  }
}

class AdminDashboardScreen extends StatefulWidget {
  final List<LoanApplicationRecord> applications;
  final FormFieldConfig formConfig;
  final Future<void> Function(FormFieldConfig) onConfigChanged;
  final Future<void> Function(LoanApplicationRecord) onDecisionChanged;

  const AdminDashboardScreen({
    super.key,
    required this.applications,
    required this.formConfig,
    required this.onConfigChanged,
    required this.onDecisionChanged,
  });

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _tabIndex = 0; // 0 = Applications, 1 = Edit / Link / Fields
  late FormFieldConfig _draftConfig;
  late final TextEditingController _referralLinkCtrl;

  @override
  void initState() {
    super.initState();
    _draftConfig = FormFieldConfig.fromJson(widget.formConfig.toJson());
    _referralLinkCtrl =
        TextEditingController(text: _draftConfig.referralBaseLink);
  }

  @override
  void dispose() {
    _referralLinkCtrl.dispose();
    super.dispose();
  }

  Future<void> _persistDraft() async {
    _draftConfig.referralBaseLink = _referralLinkCtrl.text.trim().isEmpty
        ? 'https://payvexloan.app/join?ref={code}'
        : _referralLinkCtrl.text.trim();
    await widget.onConfigChanged(
      FormFieldConfig.fromJson(_draftConfig.toJson()),
    );
  }

  Future<void> _toggleField(void Function() updater) async {
    setState(updater);
    await _persistDraft();
  }

  Future<void> _openDetailEditor({CustomDetailItem? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final valueCtrl = TextEditingController(text: existing?.value ?? '');
    bool enabled = existing?.enabled ?? true;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text(existing == null ? 'Add New Detail' : 'Edit Detail'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Detail Label / Title',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: titleCtrl,
                      decoration:
                          payvexInputDecoration('e.g. Guarantor / M-Pesa / Note'),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Default Value / Hint',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: valueCtrl,
                      decoration:
                          payvexInputDecoration('Enter default value or hint'),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeColor: kGreen,
                      title: const Text('Show in Form'),
                      value: enabled,
                      onChanged: (v) => setDialogState(() => enabled = v),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kGreen,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    final title = titleCtrl.text.trim();
                    final val = valueCtrl.text.trim();
                    if (title.isEmpty) return;

                    setState(() {
                      if (existing != null) {
                        existing.title = title;
                        existing.value = val;
                        existing.enabled = enabled;
                      } else {
                        _draftConfig.customDetails.add(
                          CustomDetailItem(
                            id: 'detail_${DateTime.now().millisecondsSinceEpoch}',
                            title: title,
                            value: val,
                            enabled: enabled,
                          ),
                        );
                      }
                    });
                    await _persistDraft();
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final orderedApps = [...widget.applications]
      ..sort((a, b) => b.submittedAtMs.compareTo(a.submittedAtMs));

    return Scaffold(
      appBar: const PayvexHeader(title: 'Admin Dashboard', showBack: true),
      body: _tabIndex == 0
          ? orderedApps.isEmpty
              ? const Center(child: Text('No submitted applications yet.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: orderedApps.length,
                  itemBuilder: (context, index) {
                    final app = orderedApps[index];
                    final isApproved = app.status == ApprovalStatus.approved;
                    return Card(
                      color: Colors.white,
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        title: Text(
                          '#${index + 1} • ${app.fullName} (${app.applicationId})',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, color: kNavy),
                        ),
                        subtitle: Text(
                          '${app.country}, ${app.city} • ${app.phoneNumber} • \$${app.loanAmountUsd.toStringAsFixed(2)} • ${app.durationDays} days',
                        ),
                        trailing: Text(
                          statusLabel(app.status),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isApproved
                                ? kGreen
                                : app.status == ApprovalStatus.rejected
                                    ? Colors.red
                                    : Colors.amber.shade800,
                          ),
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ApplicantDetailScreen(
                                record: app,
                                onStatusUpdated: () async {
                                  if (mounted) setState(() {});
                                  await widget.onDecisionChanged(app);
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Edit Link, Details & Form Fields',
                        style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: kNavy),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _openDetailEditor(),
                      icon: const Icon(Icons.add, size: 18, color: Colors.white),
                      label: const Text(
                        'Add Detail',
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kGreen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Changes save automatically and sync to users with the app anytime.',
                  style: TextStyle(color: Colors.black54, fontSize: 13),
                ),
                const SizedBox(height: 14),
                _configCard(
                  'Referral Link Settings (+\$${kReferralBonusUsd.toStringAsFixed(2)} USD per Referral)',
                  [
                    const Text(
                      'Base Referral Link (use {code} where user referral code should appear):',
                      style: TextStyle(fontSize: 13, color: Colors.black87),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _referralLinkCtrl,
                      decoration: payvexInputDecoration(
                          'https://payvexloan.app/join?ref={code}'),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          await _persistDraft();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Referral link saved.'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.save, color: Colors.white),
                        label: const Text(
                          'Save Referral Link',
                          style: TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kNavy,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                _configCard(
                  'Custom / Editable Details',
                  _draftConfig.customDetails.isEmpty
                      ? [
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'No custom details added yet. Tap "Add Detail" above to create one.',
                              style: TextStyle(
                                  color: Colors.black54, fontSize: 13),
                            ),
                          ),
                        ]
                      : _draftConfig.customDetails.map((item) {
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              item.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              item.value.isNotEmpty
                                  ? '${item.value} • ${item.enabled ? 'Active' : 'Hidden'}'
                                  : (item.enabled ? 'Active' : 'Hidden'),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit, color: kNavy),
                                  onPressed: () =>
                                      _openDetailEditor(existing: item),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete,
                                      color: Colors.red),
                                  onPressed: () async {
                                    setState(() {
                                      _draftConfig.customDetails.removeWhere(
                                          (d) => d.id == item.id);
                                    });
                                    await _persistDraft();
                                  },
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                ),
                _configCard('Step 1: Personal & Contact', [
                  _switchTile('Date of Birth', _draftConfig.showDob,
                      (v) => _toggleField(() => _draftConfig.showDob = v)),
                  _switchTile('Gender', _draftConfig.showGender,
                      (v) => _toggleField(() => _draftConfig.showGender = v)),
                  _switchTile('Email Address', _draftConfig.showEmail,
                      (v) => _toggleField(() => _draftConfig.showEmail = v)),
                  _switchTile('Country', _draftConfig.showCountry,
                      (v) => _toggleField(() => _draftConfig.showCountry = v)),
                  _switchTile('City', _draftConfig.showCity,
                      (v) => _toggleField(() => _draftConfig.showCity = v)),
                  _switchTile('Postal Code', _draftConfig.showPostalCode,
                      (v) => _toggleField(() => _draftConfig.showPostalCode = v)),
                ]),
                _configCard('Step 2: Employment & Emergency Contact', [
                  _switchTile(
                      'Employment Status',
                      _draftConfig.showEmploymentStatus,
                      (v) => _toggleField(
                          () => _draftConfig.showEmploymentStatus = v)),
                  _switchTile('Employer / Business', _draftConfig.showEmployer,
                      (v) => _toggleField(() => _draftConfig.showEmployer = v)),
                  _switchTile('Monthly Income', _draftConfig.showMonthlyIncome,
                      (v) => _toggleField(() => _draftConfig.showMonthlyIncome = v)),
                  _switchTile(
                      'Emergency Contact Details',
                      _draftConfig.showEmergencyContact,
                      (v) => _toggleField(
                          () => _draftConfig.showEmergencyContact = v)),
                ]),
                _configCard('Step 3: Loan & Bank Details', [
                  _switchTile('Repayment Duration', _draftConfig.showDuration,
                      (v) => _toggleField(() => _draftConfig.showDuration = v)),
                  _switchTile('Loan Purpose', _draftConfig.showPurpose,
                      (v) => _toggleField(() => _draftConfig.showPurpose = v)),
                  _switchTile('Bank Account Details', _draftConfig.showBankDetails,
                      (v) => _toggleField(() => _draftConfig.showBankDetails = v)),
                ]),
                _configCard('Step 4: ID & Selfie Verification', [
                  _switchTile('ID Type', _draftConfig.showIdType,
                      (v) => _toggleField(() => _draftConfig.showIdType = v)),
                  _switchTile('Front ID, Back ID & Selfie',
                      _draftConfig.showIdUploads,
                      (v) => _toggleField(() => _draftConfig.showIdUploads = v)),
                ]),
                _configCard('Step 5: Agreement & PIN', [
                  _switchTile('Terms Agreement', _draftConfig.showAgreement,
                      (v) => _toggleField(() => _draftConfig.showAgreement = v)),
                  _switchTile('4-Digit PIN', _draftConfig.showPin,
                      (v) => _toggleField(() => _draftConfig.showPin = v)),
                ]),
              ],
            ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tabIndex,
        selectedItemColor: kNavy,
        onTap: (i) => setState(() => _tabIndex = i),
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.assignment), label: 'Applications'),
          BottomNavigationBarItem(
              icon: Icon(Icons.tune), label: 'Edit / Link / Fields'),
        ],
      ),
    );
  }

  Widget _configCard(String title, List<Widget> tiles) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kBorderGray),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.bold, color: kNavy),
          ),
          const SizedBox(height: 6),
          ...tiles,
        ],
      ),
    );
  }

  Widget _switchTile(
    String label,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      activeColor: kGreen,
      title: Text(label, style: const TextStyle(fontSize: 14)),
      subtitle: Text(
        value ? 'Active (Shown in form)' : 'Turned Off / Hidden',
        style: TextStyle(
          fontSize: 12,
          color: value ? kGreen : Colors.red,
          fontWeight: FontWeight.w600,
        ),
      ),
      value: value,
      onChanged: onChanged,
    );
  }
}

class ApplicantDetailScreen extends StatefulWidget {
  final LoanApplicationRecord record;
  final Future<void> Function() onStatusUpdated;

  const ApplicantDetailScreen({
    super.key,
    required this.record,
    required this.onStatusUpdated,
  });

  @override
  State<ApplicantDetailScreen> createState() => _ApplicantDetailScreenState();
}

class _ApplicantDetailScreenState extends State<ApplicantDetailScreen> {
  Future<void> _setStatus(ApprovalStatus nextStatus) async {
    setState(() {
      widget.record.status = nextStatus;
    });
    await widget.onStatusUpdated();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Status updated to ${statusLabel(nextStatus)}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.record;
    return Scaffold(
      appBar: PayvexHeader(title: r.fullName, showBack: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionCard('Account & Status', [
              'Application ID: ${r.applicationId}',
              'Account Name: ${r.accountName}',
              'Account Phone: ${r.accountPhone}',
              'Current Status: ${statusLabel(r.status)}',
            ]),
            _sectionCard('Step 1: Personal & Contact Details', [
              'Full Name: ${r.fullName}',
              'Date of Birth: ${r.dateOfBirth}',
              'Gender: ${r.gender}',
              'Phone Number: ${r.phoneNumber}',
              'Email Address: ${r.email}',
              'Country: ${r.country}',
              'City: ${r.city}',
              'Postal Code: ${r.postalCode}',
            ]),
            _sectionCard('Step 2: Employment, Income & Emergency Contact', [
              'Employment Status: ${r.employmentStatus}',
              'Employer / Business Name: ${r.employerOrBusiness}',
              'Monthly Income (USD): \$${r.monthlyIncome}',
              'Emergency Contact Name: ${r.emergencyContactName}',
              'Emergency Contact Phone: ${r.emergencyContactPhone}',
              'Relationship: ${r.relationship}',
            ]),
            _sectionCard('Step 3: Loan Amount & Active Bank Account', [
              'Loan Amount: \$${r.loanAmountUsd.toStringAsFixed(2)}',
              'Repayment Duration: ${r.durationDays} days',
              'Loan Purpose: ${r.loanPurpose}',
              'Bank Country: ${r.bankCountry}',
              'Bank Name: ${r.bankName}',
              'Account Holder Name: ${r.accountHolderName}',
              'Account Number / IBAN: ${r.accountNumberOrIban}',
              'SWIFT / BIC / Routing: ${r.swiftOrRouting}',
            ]),
            _sectionCard('Step 4: ID & Selfie Verification', [
              'ID Type: ${r.idType}',
              'Front ID File: ${r.frontIdFileName}',
              'Back ID File: ${r.backIdFileName}',
              'Live Selfie File: ${r.selfieFileName}',
            ]),
            _sectionCard('Step 5: Agreement & 4-Digit PIN', [
              'Agreement Accepted: ${r.agreementAccepted ? 'Yes' : 'No'}',
              '4-Digit PIN: ${r.pinCode}',
            ]),
            if (r.extraDetails.isNotEmpty)
              _sectionCard(
                'Additional Details',
                r.extraDetails.entries
                    .map((e) => '${e.key}: ${e.value}')
                    .toList(),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () => _setStatus(ApprovalStatus.approved),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kGreen,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text(
                        'Approve',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () => _setStatus(ApprovalStatus.rejected),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                      ),
                      child: const Text(
                        'Reject',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard(String heading, List<String> lines) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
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
            heading,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: kNavy,
            ),
          ),
          const SizedBox(height: 8),
          ...lines.map(
            (line) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(line, style: const TextStyle(fontSize: 13)),
            ),
          ),
        ],
      ),
    );
  }
}

class PayvexHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showBack;
  final VoidCallback? onBack;

  const PayvexHeader({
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
      title: Row(
        children: [
          const Icon(Icons.verified_user_outlined, color: kGreen, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

InputDecoration payvexInputDecoration(String hint) {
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
