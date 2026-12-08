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

const String kStorageAppsKey = 'payvex_loan_applications_v2';
const String kStorageUserKey = 'payvex_current_user_v2';
const String kStorageFormConfigKey = 'payvex_form_field_config_v2';

const String kAdminName = 'meshack';
const String kAdminCanonicalPhone = '794363801';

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
  });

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
      };

  factory FormFieldConfig.fromJson(Map<String, dynamic> json) {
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

  UserAccount({
    required this.fullName,
    required this.phoneNumber,
    required this.password,
    this.profileImagePath,
    this.isAdmin = false,
    this.status = ApprovalStatus.unverifiedPending,
  });

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'phoneNumber': phoneNumber,
        'password': password,
        'profileImagePath': profileImagePath,
        'isAdmin': isAdmin,
        'status': status.name,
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
        'status': status.name,
      };

  factory LoanApplicationRecord.fromJson(Map<String, dynamic> json) {
    final appId = json['applicationId'] as String? ?? '';
    final parsedIdMs = int.tryParse(appId.replaceFirst('PVX-', '')) ?? 0;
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
      status: ApprovalStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => ApprovalStatus.submittedPendingReview,
      ),
    );
  }
}

class LoanStore {
  static Future<List<LoanApplicationRecord>> loadApplications() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kStorageAppsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    final list = decoded
        .map((item) => LoanApplicationRecord.fromJson(item as Map<String, dynamic>))
        .toList();
    list.sort((a, b) => b.submittedAtMs.compareTo(a.submittedAtMs));
    return list;
  }

  static Future<void> saveApplications(List<LoanApplicationRecord> apps) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(apps.map((e) => e.toJson()).toList());
    await prefs.setString(kStorageAppsKey, encoded);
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
    } else {
      await prefs.setString(kStorageUserKey, jsonEncode(user.toJson()));
    }
  }

  static Future<FormFieldConfig> loadFormConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kStorageFormConfigKey);
    if (raw == null || raw.isEmpty) return FormFieldConfig();
    return FormFieldConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  static Future<void> saveFormConfig(FormFieldConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kStorageFormConfigKey, jsonEncode(config.toJson()));
  }
}

String statusLabel(ApprovalStatus status) {
  switch (status) {
    case ApprovalStatus.unverifiedPending:
      return 'Unverified';
    case ApprovalStatus.submittedPendingReview:
      return 'Pending Review';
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
      return Colors.amber.shade800;
    case ApprovalStatus.unverifiedPending:
      return Colors.white;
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

  List<LoanApplicationRecord> _applications = [];
  FormFieldConfig _formConfig = FormFieldConfig();
  UserAccount? _registeredAccount;
  bool _isReturningUser = false;
  bool _loading = true;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _initState();
  }

  Future<void> _initState() async {
    final apps = await LoanStore.loadApplications();
    final user = await LoanStore.loadUser();
    final cfg = await LoanStore.loadFormConfig();
    if (!mounted) return;
    setState(() {
      _applications = apps;
      _formConfig = cfg;
      _registeredAccount = user;
      _isReturningUser = user != null && user.password.isNotEmpty;
      if (_isReturningUser && user != null) {
        _nameController.text = user.fullName;
        _phoneController.text = user.phoneNumber;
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

    if (_isReturningUser && _registeredAccount != null) {
      final matchesStoredUser =
          canonicalPhone(phone) == canonicalPhone(_registeredAccount!.phoneNumber) &&
              name.toLowerCase() == _registeredAccount!.fullName.toLowerCase() &&
              password == _registeredAccount!.password;

      if (!matchesStoredUser) {
        setState(() {
          _errorText = 'Invalid name, phone number, or password.';
        });
        return;
      }

      _registeredAccount!.isAdmin = isAdminCredentials(name, phone);
      await LoanStore.saveUser(_registeredAccount);
      if (!mounted) return;
      await _openDashboard(_registeredAccount!);
      return;
    }

    final existingApps = _applications
        .where((a) => canonicalPhone(a.accountPhone) == canonicalPhone(phone))
        .toList();

    final createdUser = UserAccount(
      fullName: name,
      phoneNumber: phone,
      password: password,
      isAdmin: isAdminCredentials(name, phone),
      status: existingApps.isNotEmpty
          ? existingApps.first.status
          : ApprovalStatus.unverifiedPending,
    );

    setState(() {
      _registeredAccount = createdUser;
      _isReturningUser = true;
      _errorText = null;
    });
    await LoanStore.saveUser(createdUser);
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
            setState(() => _registeredAccount = updated);
            await LoanStore.saveUser(updated);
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
            await LoanStore.saveApplications(_applications);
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
              Text(
                _isReturningUser ? 'Login' : 'Create Account',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: kNavy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _isReturningUser
                    ? 'Enter your name, phone number, and password to sign in.'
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
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorText!,
                  style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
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
                    _isReturningUser ? 'Login' : 'Create Account',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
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
  int _navIndex = 0;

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
                        const Text(
                          '\$500.00',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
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
                  ? const Center(child: Text('No loan applications submitted yet.'))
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
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              'Bank: ${item.bankName} • ${item.durationDays} days',
                            ),
                            trailing: Text(
                              statusLabel(item.status),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: statusColor(item.status) == Colors.white
                                    ? kNavy
                                    : statusColor(item.status),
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
                          leading: _buildAvatar(radius: 22),
                          title: Text(
                            widget.user.fullName,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(widget.user.phoneNumber),
                          trailing: Text(
                            statusLabel(status),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isApproved ? kGreen : Colors.black54,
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
                          icon: const Icon(Icons.photo_library, color: kNavy),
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
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AdminDashboardScreen(
                                    applications: widget.applications,
                                    formConfig: widget.formConfig,
                                    onConfigChanged: widget.onConfigChanged,
                                    onDecisionChanged: () async {
                                      if (mounted) setState(() {});
                                      await LoanStore.saveApplications(
                                          widget.applications);
                                    },
                                  ),
                                ),
                              );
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
        selectedItemColor: kNavy,
        onTap: (i) => setState(() => _navIndex = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.description), label: 'Loans'),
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

  FormFieldConfig get _cfg => widget.formConfig;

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

  double _loanAmount = 100;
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
    super.dispose();
  }

  bool get _validDob {
    if (!_cfg.showDob) return true;
    final re = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    return re.hasMatch(_dobCtrl.text.trim());
  }

  bool get _validEmail {
    if (!_cfg.showEmail) return true;
    final email = _emailCtrl.text.trim();
    return email.contains('@') && email.contains('.');
  }

  bool get _step1Valid =>
      _fullNameCtrl.text.trim().isNotEmpty &&
      _validDob &&
      (!_cfg.showGender || _gender != null) &&
      digitsOnly(_phoneCtrl.text).length >= 7 &&
      _validEmail &&
      (!_cfg.showCountry || _countryCtrl.text.trim().isNotEmpty) &&
      (!_cfg.showCity || _cityCtrl.text.trim().isNotEmpty) &&
      (!_cfg.showPostalCode || _postalCtrl.text.trim().isNotEmpty);

  bool get _step2Valid =>
      (!_cfg.showEmploymentStatus || _employmentStatus != null) &&
      (!_cfg.showEmployer || _employerCtrl.text.trim().isNotEmpty) &&
      (!_cfg.showMonthlyIncome ||
          (double.tryParse(_incomeCtrl.text.trim()) ?? 0) > 0) &&
      (!_cfg.showEmergencyContact ||
          (_emergencyNameCtrl.text.trim().isNotEmpty &&
              digitsOnly(_emergencyPhoneCtrl.text).length >= 7 &&
              _relationshipCtrl.text.trim().isNotEmpty));

  bool get _step3Valid =>
      _loanAmount > 0 &&
      _loanAmount <= 500 &&
      (!_cfg.showPurpose || _purposeCtrl.text.trim().isNotEmpty) &&
      (!_cfg.showBankDetails ||
          (_bankCountryCtrl.text.trim().isNotEmpty &&
              _bankNameCtrl.text.trim().isNotEmpty &&
              _holderNameCtrl.text.trim().isNotEmpty &&
              _accountNumberCtrl.text.trim().isNotEmpty &&
              _swiftRoutingCtrl.text.trim().isNotEmpty));

  bool get _step4Valid =>
      (!_cfg.showIdType || _idType != null) &&
      (!_cfg.showIdUploads ||
          (_frontIdName != null && _backIdName != null && _selfieName != null));

  bool get _step5Valid =>
      !_submitting &&
      (!_cfg.showAgreement || _agreementAccepted) &&
      (!_cfg.showPin ||
          (_pinCtrl.text.length == 4 && int.tryParse(_pinCtrl.text) != null));

  void _goToNextStep() {
    if (_step == 0 && _step1Valid) {
      setState(() => _step = 1);
    } else if (_step == 1 && _step2Valid) {
      setState(() => _step = 2);
    } else if (_step == 2 && _step3Valid) {
      setState(() => _step = 3);
    } else if (_step == 3 && _step4Valid) {
      setState(() => _step = 4);
    }
  }

  String get _bottomButtonLabel {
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
      setState(() => onPicked(res.files.single.name));
    }
  }

  Future<void> _submitApplication() async {
    if (!_step5Valid) return;
    setState(() => _submitting = true);

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final record = LoanApplicationRecord(
      applicationId: 'PVX-$nowMs',
      submittedAtMs: nowMs,
      accountName: widget.user.fullName,
      accountPhone: widget.user.phoneNumber,
      fullName: _fullNameCtrl.text.trim(),
      dateOfBirth: _dobCtrl.text.trim().isEmpty ? 'N/A' : _dobCtrl.text.trim(),
      gender: _gender ?? 'N/A',
      phoneNumber: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim().isEmpty ? 'N/A' : _emailCtrl.text.trim(),
      country: _countryCtrl.text.trim().isEmpty ? 'N/A' : _countryCtrl.text.trim(),
      city: _cityCtrl.text.trim().isEmpty ? 'N/A' : _cityCtrl.text.trim(),
      postalCode: _postalCtrl.text.trim().isEmpty ? 'N/A' : _postalCtrl.text.trim(),
      employmentStatus: _employmentStatus ?? 'N/A',
      employerOrBusiness:
          _employerCtrl.text.trim().isEmpty ? 'N/A' : _employerCtrl.text.trim(),
      monthlyIncome: _incomeCtrl.text.trim().isEmpty ? '0' : _incomeCtrl.text.trim(),
      emergencyContactName: _emergencyNameCtrl.text.trim().isEmpty
          ? 'N/A'
          : _emergencyNameCtrl.text.trim(),
      emergencyContactPhone: _emergencyPhoneCtrl.text.trim().isEmpty
          ? 'N/A'
          : _emergencyPhoneCtrl.text.trim(),
      relationship:
          _relationshipCtrl.text.trim().isEmpty ? 'N/A' : _relationshipCtrl.text.trim(),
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
      status: ApprovalStatus.submittedPendingReview,
    );

    await widget.onSubmit(record);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Application submitted for review.')),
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
              child: _buildCurrentStepBody(),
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
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: kNavy),
            ),
            const SizedBox(height: 14),
            _fieldLabel('Full Name'),
            TextField(
              controller: _fullNameCtrl,
              onChanged: (_) => setState(() {}),
              decoration: payvexInputDecoration('Enter full name'),
            ),
            const SizedBox(height: 12),
            if (_cfg.showDob) ...[
              _fieldLabel('Date of Birth (YYYY-MM-DD)'),
              TextField(
                controller: _dobCtrl,
                keyboardType: TextInputType.datetime,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('YYYY-MM-DD (e.g. 1998-05-20)'),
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
                onChanged: (v) => setState(() => _gender = v),
              ),
              const SizedBox(height: 12),
            ],
            _fieldLabel('Phone Number'),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              onChanged: (_) => setState(() {}),
              decoration: payvexInputDecoration('e.g. +254 712 345 678'),
            ),
            const SizedBox(height: 12),
            if (_cfg.showEmail) ...[
              _fieldLabel('Email Address'),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('name@example.com'),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showCountry) ...[
              _fieldLabel('Country'),
              TextField(
                controller: _countryCtrl,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('Enter country'),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showCity) ...[
              _fieldLabel('City'),
              TextField(
                controller: _cityCtrl,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('Enter city'),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showPostalCode) ...[
              _fieldLabel('Postal Code'),
              TextField(
                controller: _postalCtrl,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('Enter postal / zip code'),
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
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: kNavy),
            ),
            const SizedBox(height: 14),
            if (_cfg.showEmploymentStatus) ...[
              _fieldLabel('Employment Status'),
              DropdownButtonFormField<String>(
                value: _employmentStatus,
                decoration: payvexInputDecoration('Select employment status'),
                items: const [
                  DropdownMenuItem(value: 'Employed', child: Text('Employed')),
                  DropdownMenuItem(value: 'Self-Employed', child: Text('Self-Employed')),
                  DropdownMenuItem(
                      value: 'Business Owner', child: Text('Business Owner')),
                ],
                onChanged: (v) => setState(() => _employmentStatus = v),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showEmployer) ...[
              _fieldLabel('Employer / Business Name'),
              TextField(
                controller: _employerCtrl,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('Enter employer or business name'),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showMonthlyIncome) ...[
              _fieldLabel('Monthly Income (USD)'),
              TextField(
                controller: _incomeCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('e.g. 1200'),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showEmergencyContact) ...[
              _fieldLabel('Emergency Contact Name'),
              TextField(
                controller: _emergencyNameCtrl,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('Full name of emergency contact'),
              ),
              const SizedBox(height: 12),
              _fieldLabel('Emergency Contact Phone'),
              TextField(
                controller: _emergencyPhoneCtrl,
                keyboardType: TextInputType.phone,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('Emergency contact phone number'),
              ),
              const SizedBox(height: 12),
              _fieldLabel('Relationship'),
              TextField(
                controller: _relationshipCtrl,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('e.g. Spouse, Parent, Sibling'),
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
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: kNavy),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _fieldLabel('Loan Amount (Max \$500)'),
                Text(
                  '\$${_loanAmount.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: kNavy,
                  ),
                ),
              ],
            ),
            Slider(
              value: _loanAmount,
              min: 50,
              max: 500,
              divisions: 45,
              activeColor: kGreen,
              onChanged: (v) => setState(() => _loanAmount = v),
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
                onChanged: (v) => setState(() => _durationDays = v ?? 30),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showPurpose) ...[
              _fieldLabel('Loan Purpose'),
              TextField(
                controller: _purposeCtrl,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('e.g. Business, Medical, Travel'),
              ),
              const SizedBox(height: 12),
            ],
            if (_cfg.showBankDetails) ...[
              _fieldLabel('Bank Country'),
              TextField(
                controller: _bankCountryCtrl,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('Enter bank country'),
              ),
              const SizedBox(height: 12),
              _fieldLabel('Bank Name'),
              TextField(
                controller: _bankNameCtrl,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('Enter active bank name'),
              ),
              const SizedBox(height: 12),
              _fieldLabel('Account Holder Name'),
              TextField(
                controller: _holderNameCtrl,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('Name as on bank account'),
              ),
              const SizedBox(height: 12),
              _fieldLabel('Account Number or IBAN'),
              TextField(
                controller: _accountNumberCtrl,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('Enter account number or IBAN'),
              ),
              const SizedBox(height: 12),
              _fieldLabel('SWIFT / BIC or Routing Number'),
              TextField(
                controller: _swiftRoutingCtrl,
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('Enter SWIFT/BIC or Routing Number'),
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
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: kNavy),
            ),
            const SizedBox(height: 14),
            if (_cfg.showIdType) ...[
              _fieldLabel('ID Type'),
              DropdownButtonFormField<String>(
                value: _idType,
                decoration: payvexInputDecoration('Select ID type'),
                items: const [
                  DropdownMenuItem(value: 'National ID', child: Text('National ID')),
                  DropdownMenuItem(value: 'Passport', child: Text('Passport')),
                  DropdownMenuItem(
                      value: 'Driver License', child: Text('Driver License')),
                ],
                onChanged: (v) => setState(() => _idType = v),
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
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: kNavy),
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
                  onChanged: (v) => setState(() => _agreementAccepted = v ?? false),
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
                onChanged: (_) => setState(() {}),
                decoration: payvexInputDecoration('Enter 4-digit PIN'),
              ),
            ],
          ],
        );
    }
  }

  Widget _buildBottomActionBar() {
    if (_step < 4) {
      return Container(
        padding: const EdgeInsets.all(16),
        color: Colors.white,
        width: double.infinity,
        child: SizedBox(
          height: 50,
          child: ElevatedButton(
            onPressed: _goToNextStep,
            style: ElevatedButton.styleFrom(
              backgroundColor: kGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(
              _bottomButtonLabel,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.white,
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton(
              onPressed: () => setState(() => _step = 4),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: kNavy),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(
                _bottomButtonLabel,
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
              onPressed: _step5Valid ? _submitApplication : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: kGreen,
                disabledBackgroundColor: Colors.grey.shade300,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
            ),
          ),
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
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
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
  final Future<void> Function() onDecisionChanged;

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
  int _tabIndex = 0; // 0 = Applications, 1 = Form Field Controls
  late FormFieldConfig _draftConfig;

  @override
  void initState() {
    super.initState();
    _draftConfig = FormFieldConfig.fromJson(widget.formConfig.toJson());
  }

  Future<void> _toggleField(void Function() updater) async {
    setState(updater);
    await widget.onConfigChanged(
      FormFieldConfig.fromJson(_draftConfig.toJson()),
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
                                    : kNavy,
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
                                  await widget.onDecisionChanged();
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
                const Text(
                  'Form Field Controls',
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold, color: kNavy),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Turn off / hide fields you do not want applicants to fill.',
                  style: TextStyle(color: Colors.black54, fontSize: 13),
                ),
                const SizedBox(height: 14),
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
                  _switchTile('Front ID, Back ID & Selfie', _draftConfig.showIdUploads,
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
          BottomNavigationBarItem(icon: Icon(Icons.tune), label: 'Form Fields'),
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
