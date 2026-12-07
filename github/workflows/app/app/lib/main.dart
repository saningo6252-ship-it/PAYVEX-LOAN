import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const PayvexLoanApp());
}

const Color kNavy = Color(0xFF0A192F);
const Color kNavyLight = Color(0xFF172A45);
const Color kGreen = Color(0xFF00C853);
const Color kBgLight = Color(0xFFF4F6F9);
const Color kBorderGray = Color(0xFFD0D7DE);

enum ApprovalStatus {
  unverifiedPending,
  submittedPendingReview,
  approved,
  rejected,
}

class UserAccount {
  final String fullName;
  final String phoneNumber;
  ApprovalStatus status;

  UserAccount({
    required this.fullName,
    required this.phoneNumber,
    this.status = ApprovalStatus.unverifiedPending,
  });
}

class LoanApplicationRecord {
  final String applicationId;
  final String accountName;
  final String accountPhone;

  // Page 1
  final String fullName;
  final String dateOfBirth;
  final String gender;
  final String phoneNumber;
  final String email;
  final String country;
  final String city;
  final String postalCode;

  // Page 2
  final String employmentStatus;
  final String employerOrBusiness;
  final String monthlyIncome;
  final String emergencyContactName;
  final String emergencyContactPhone;
  final String relationship;

  // Page 3
  final double loanAmountUsd;
  final int durationDays;
  final String loanPurpose;
  final String bankCountry;
  final String bankName;
  final String accountHolderName;
  final String accountNumberOrIban;
  final String swiftOrRouting;

  // Page 4
  final String idType;
  final String frontIdFileName;
  final String backIdFileName;
  final String selfieFileName;

  // Page 5
  final bool agreementAccepted;
  final String pinCode;

  ApprovalStatus status;

  LoanApplicationRecord({
    required this.applicationId,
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
      home: const RoleEntryScreen(),
    );
  }
}

class RoleEntryScreen extends StatefulWidget {
  const RoleEntryScreen({super.key});

  @override
  State<RoleEntryScreen> createState() => _RoleEntryScreenState();
}

class _RoleEntryScreenState extends State<RoleEntryScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  final List<LoanApplicationRecord> _applications = [];

  bool get _canCreateUserAccount =>
      _nameController.text.trim().isNotEmpty &&
      _phoneController.text.trim().length >= 7;

  void _openUserHome() {
    if (!_canCreateUserAccount) return;
    final user = UserAccount(
      fullName: _nameController.text.trim(),
      phoneNumber: _phoneController.text.trim(),
      status: ApprovalStatus.unverifiedPending,
    );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UserDashboardScreen(
          user: user,
          applications: _applications,
          onApplicationSubmitted: (record) {
            setState(() {
              _applications.add(record);
              user.status = ApprovalStatus.submittedPendingReview;
            });
          },
        ),
      ),
    ).then((_) => setState(() {}));
  }

  void _openAdminLogin() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdminLoginScreen(
          applications: _applications,
          onDecisionChanged: () => setState(() {}),
        ),
      ),
    ).then((_) => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PayvexHeader(
        title: 'PAYVEX LOAN',
        showBack: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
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
                    'Create Account',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: kNavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Sign up with your name and phone number only.',
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Full Name',
                    style: TextStyle(fontWeight: FontWeight.w600, color: kNavy),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _nameController,
                    onChanged: (_) => setState(() {}),
                    decoration: payvexInputDecoration('Enter your full name'),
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
                    onChanged: (_) => setState(() {}),
                    decoration: payvexInputDecoration('e.g. +254 712 345 678'),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _canCreateUserAccount ? _openUserHome : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kGreen,
                        disabledBackgroundColor: Colors.grey.shade300,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Continue to Payvex Loan',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                onPressed: _openAdminLogin,
                icon: const Icon(Icons.admin_panel_settings, color: kNavy),
                label: const Text(
                  'Admin Dashboard Login',
                  style: TextStyle(color: kNavy, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: kNavy),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class UserDashboardScreen extends StatefulWidget {
  final UserAccount user;
  final List<LoanApplicationRecord> applications;
  final ValueChanged<LoanApplicationRecord> onApplicationSubmitted;

  const UserDashboardScreen({
    super.key,
    required this.user,
    required this.applications,
    required this.onApplicationSubmitted,
  });

  @override
  State<UserDashboardScreen> createState() => _UserDashboardScreenState();
}

class _UserDashboardScreenState extends State<UserDashboardScreen> {
  int _navIndex = 0;

  ApprovalStatus get _effectiveStatus {
    final matching = widget.applications
        .where((a) => a.accountPhone == widget.user.phoneNumber)
        .toList();
    if (matching.isNotEmpty) {
      return matching.last.status;
    }
    return widget.user.status;
  }

  @override
  Widget build(BuildContext context) {
    final status = _effectiveStatus;
    final isApproved = status == ApprovalStatus.approved;
    final userApps = widget.applications
        .where((a) => a.accountPhone == widget.user.phoneNumber)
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
                        const Text(
                          'Maximum Loan Limit',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          '\$500.00',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              widget.user.fullName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isApproved
                                    ? kGreen.withValues(alpha: 0.2)
                                    : Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                statusLabel(status),
                                style: TextStyle(
                                  color: isApproved ? kGreen : Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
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
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => LoanWizardScreen(
                              user: widget.user,
                              onSubmit: (record) {
                                widget.onApplicationSubmitted(record);
                                setState(() {});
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
              ? ListView.builder(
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
                        subtitle: Text('Bank: ${item.bankName}'),
                        trailing: Text(
                          statusLabel(item.status),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: item.status == ApprovalStatus.approved
                                ? kGreen
                                : kNavy,
                          ),
                        ),
                      ),
                    );
                  },
                )
              : Padding(
                  padding: const EdgeInsets.all(16),
                  child: Card(
                    color: Colors.white,
                    child: ListTile(
                      title: Text(widget.user.fullName),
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
  final ValueChanged<LoanApplicationRecord> onSubmit;

  const LoanWizardScreen({
    super.key,
    required this.user,
    required this.onSubmit,
  });

  @override
  State<LoanWizardScreen> createState() => _LoanWizardScreenState();
}

class _LoanWizardScreenState extends State<LoanWizardScreen> {
  int _step = 0; // 0..4 => Page 1..Page 5

  // Page 1 controllers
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

  // Page 2 controllers
  String? _employmentStatus;
  final TextEditingController _employerCtrl = TextEditingController();
  final TextEditingController _incomeCtrl = TextEditingController();
  final TextEditingController _emergencyNameCtrl = TextEditingController();
  final TextEditingController _emergencyPhoneCtrl = TextEditingController();
  final TextEditingController _relationshipCtrl = TextEditingController();

  // Page 3 values & controllers
  double _loanAmount = 100;
  int _durationDays = 30;
  final TextEditingController _purposeCtrl = TextEditingController();
  final TextEditingController _bankCountryCtrl = TextEditingController();
  final TextEditingController _bankNameCtrl = TextEditingController();
  final TextEditingController _holderNameCtrl = TextEditingController();
  final TextEditingController _accountNumberCtrl = TextEditingController();
  final TextEditingController _swiftRoutingCtrl = TextEditingController();

  // Page 4 values
  String? _idType;
  String? _frontIdName;
  String? _backIdName;
  String? _selfieName;

  // Page 5 values
  bool _agreementAccepted = false;
  final TextEditingController _pinCtrl = TextEditingController();

  bool get _page1Valid =>
      _fullNameCtrl.text.trim().isNotEmpty &&
      _dobCtrl.text.trim().isNotEmpty &&
      _gender != null &&
      _phoneCtrl.text.trim().length >= 7 &&
      _emailCtrl.text.trim().contains('@') &&
      _countryCtrl.text.trim().isNotEmpty &&
      _cityCtrl.text.trim().isNotEmpty &&
      _postalCtrl.text.trim().isNotEmpty;

  bool get _page2Valid =>
      _employmentStatus != null &&
      _employerCtrl.text.trim().isNotEmpty &&
      _incomeCtrl.text.trim().isNotEmpty &&
      _emergencyNameCtrl.text.trim().isNotEmpty &&
      _emergencyPhoneCtrl.text.trim().length >= 7 &&
      _relationshipCtrl.text.trim().isNotEmpty;

  bool get _page3Valid =>
      _loanAmount > 0 &&
      _loanAmount <= 500 &&
      _purposeCtrl.text.trim().isNotEmpty &&
      _bankCountryCtrl.text.trim().isNotEmpty &&
      _bankNameCtrl.text.trim().isNotEmpty &&
      _holderNameCtrl.text.trim().isNotEmpty &&
      _accountNumberCtrl.text.trim().isNotEmpty &&
      _swiftRoutingCtrl.text.trim().isNotEmpty;

  bool get _page4Valid =>
      _idType != null &&
      _frontIdName != null &&
      _backIdName != null &&
      _selfieName != null;

  bool get _page5Valid =>
      _agreementAccepted &&
      _pinCtrl.text.length == 4 &&
      int.tryParse(_pinCtrl.text) != null;

  bool get _currentNextEnabled {
    switch (_step) {
      case 0:
        return false; // No Next button on Page 1 per requirement
      case 1:
        return _page2Valid;
      case 2:
        return _page3Valid;
      case 3:
        return _page4Valid;
      default:
        return false;
    }
  }

  Future<void> _pickFile(ValueChanged<String> onPicked) async {
    final res = await FilePicker.platform.pickFiles(type: FileType.image);
    if (res != null && res.files.single.name.isNotEmpty) {
      setState(() => onPicked(res.files.single.name));
    }
  }

  void _submitApplication() {
    if (!_page5Valid) return;
    final record = LoanApplicationRecord(
      applicationId: 'PVX-${DateTime.now().millisecondsSinceEpoch}',
      accountName: widget.user.fullName,
      accountPhone: widget.user.phoneNumber,
      fullName: _fullNameCtrl.text.trim(),
      dateOfBirth: _dobCtrl.text.trim(),
      gender: _gender!,
      phoneNumber: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      country: _countryCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      postalCode: _postalCtrl.text.trim(),
      employmentStatus: _employmentStatus!,
      employerOrBusiness: _employerCtrl.text.trim(),
      monthlyIncome: _incomeCtrl.text.trim(),
      emergencyContactName: _emergencyNameCtrl.text.trim(),
      emergencyContactPhone: _emergencyPhoneCtrl.text.trim(),
      relationship: _relationshipCtrl.text.trim(),
      loanAmountUsd: _loanAmount,
      durationDays: _durationDays,
      loanPurpose: _purposeCtrl.text.trim(),
      bankCountry: _bankCountryCtrl.text.trim(),
      bankName: _bankNameCtrl.text.trim(),
      accountHolderName: _holderNameCtrl.text.trim(),
      accountNumberOrIban: _accountNumberCtrl.text.trim(),
      swiftOrRouting: _swiftRoutingCtrl.text.trim(),
      idType: _idType!,
      frontIdFileName: _frontIdName!,
      backIdFileName: _backIdName!,
      selfieFileName: _selfieName!,
      agreementAccepted: _agreementAccepted,
      pinCode: _pinCtrl.text,
      status: ApprovalStatus.submittedPendingReview,
    );
    widget.onSubmit(record);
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
            _fieldLabel('Date of Birth'),
            TextField(
              controller: _dobCtrl,
              onChanged: (_) => setState(() {}),
              decoration: payvexInputDecoration('YYYY-MM-DD'),
            ),
            const SizedBox(height: 12),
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
            _fieldLabel('Phone Number'),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              onChanged: (_) => setState(() {}),
              decoration: payvexInputDecoration('e.g. +254 712 345 678'),
            ),
            const SizedBox(height: 12),
            _fieldLabel('Email Address'),
            TextField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              onChanged: (_) => setState(() {}),
              decoration: payvexInputDecoration('name@example.com'),
            ),
            const SizedBox(height: 12),
            _fieldLabel('Country'),
            TextField(
              controller: _countryCtrl,
              onChanged: (_) => setState(() {}),
              decoration: payvexInputDecoration('Enter country'),
            ),
            const SizedBox(height: 12),
            _fieldLabel('City'),
            TextField(
              controller: _cityCtrl,
              onChanged: (_) => setState(() {}),
              decoration: payvexInputDecoration('Enter city'),
            ),
            const SizedBox(height: 12),
            _fieldLabel('Postal Code'),
            TextField(
              controller: _postalCtrl,
              onChanged: (_) => setState(() {}),
              decoration: payvexInputDecoration('Enter postal / zip code'),
            ),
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
            _fieldLabel('Employment Status'),
            DropdownButtonFormField<String>(
              value: _employmentStatus,
              decoration: payvexInputDecoration('Select employment status'),
              items: const [
                DropdownMenuItem(value: 'Employed', child: Text('Employed')),
                DropdownMenuItem(value: 'Self-Employed', child: Text('Self-Employed')),
                DropdownMenuItem(value: 'Business Owner', child: Text('Business Owner')),
              ],
              onChanged: (v) => setState(() => _employmentStatus = v),
            ),
            const SizedBox(height: 12),
            _fieldLabel('Employer / Business Name'),
            TextField(
              controller: _employerCtrl,
              onChanged: (_) => setState(() {}),
              decoration: payvexInputDecoration('Enter employer or business name'),
            ),
            const SizedBox(height: 12),
            _fieldLabel('Monthly Income (USD)'),
            TextField(
              controller: _incomeCtrl,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: payvexInputDecoration('e.g. 1200'),
            ),
            const SizedBox(height: 12),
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
            _fieldLabel('Loan Purpose'),
            TextField(
              controller: _purposeCtrl,
              onChanged: (_) => setState(() {}),
              decoration: payvexInputDecoration('e.g. Business, Medical, Travel'),
            ),
            const SizedBox(height: 12),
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
            _fieldLabel('ID Type'),
            DropdownButtonFormField<String>(
              value: _idType,
              decoration: payvexInputDecoration('Select ID type'),
              items: const [
                DropdownMenuItem(value: 'National ID', child: Text('National ID')),
                DropdownMenuItem(value: 'Passport', child: Text('Passport')),
                DropdownMenuItem(value: 'Driver License', child: Text('Driver License')),
              ],
              onChanged: (v) => setState(() => _idType = v),
            ),
            const SizedBox(height: 14),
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
        );
    }
  }

  Widget _buildBottomActionBar() {
    if (_step == 0) {
      return Container(
        padding: const EdgeInsets.all(16),
        color: Colors.white,
        width: double.infinity,
        child: SizedBox(
          height: 50,
          child: ElevatedButton(
            onPressed: _page1Valid ? () => setState(() => _step = 1) : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: kGreen,
              disabledBackgroundColor: Colors.grey.shade300,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text(
              'Continue',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
        ),
      );
    }

    if (_step < 4) {
      return Container(
        padding: const EdgeInsets.all(16),
        color: Colors.white,
        width: double.infinity,
        child: SizedBox(
          height: 50,
          child: ElevatedButton(
            onPressed: _currentNextEnabled ? () => setState(() => _step++) : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: kGreen,
              disabledBackgroundColor: Colors.grey.shade300,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text(
              'Next',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.white,
      width: double.infinity,
      child: SizedBox(
        height: 50,
        child: ElevatedButton(
          onPressed: _page5Valid ? _submitApplication : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: kGreen,
            disabledBackgroundColor: Colors.grey.shade300,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: const Text(
            'Submit Application',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
        ),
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

class AdminLoginScreen extends StatefulWidget {
  final List<LoanApplicationRecord> applications;
  final VoidCallback onDecisionChanged;

  const AdminLoginScreen({
    super.key,
    required this.applications,
    required this.onDecisionChanged,
  });

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  String? _errorText;

  String _normalizePhone(String input) => input.replaceAll(RegExp(r'\D'), '');

  void _attemptLogin() {
    final enteredName = _nameCtrl.text.trim().toLowerCase();
    final enteredPhone = _normalizePhone(_phoneCtrl.text);

    if (enteredName == 'meshack' && enteredPhone == '0794363801') {
      setState(() => _errorText = null);
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => AdminDashboardScreen(
            applications: widget.applications,
            onDecisionChanged: widget.onDecisionChanged,
          ),
        ),
      );
    } else {
      setState(() {
        _errorText = 'Access denied. Admin login is restricted to Meshack (0794 363801).';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PayvexHeader(title: 'Admin Login', showBack: true),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Admin Name',
              style: TextStyle(fontWeight: FontWeight.w600, color: kNavy),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nameCtrl,
              decoration: payvexInputDecoration('Enter admin name'),
            ),
            const SizedBox(height: 14),
            const Text(
              'Admin Phone Number',
              style: TextStyle(fontWeight: FontWeight.w600, color: kNavy),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: payvexInputDecoration('Enter admin phone number'),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorText!,
                style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _attemptLogin,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kNavy,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Sign In as Admin'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminDashboardScreen extends StatefulWidget {
  final List<LoanApplicationRecord> applications;
  final VoidCallback onDecisionChanged;

  const AdminDashboardScreen({
    super.key,
    required this.applications,
    required this.onDecisionChanged,
  });

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PayvexHeader(title: 'Admin Dashboard', showBack: true),
      body: widget.applications.isEmpty
          ? const Center(child: Text('No submitted applications yet.'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: widget.applications.length,
              itemBuilder: (context, index) {
                final app = widget.applications[index];
                final isApproved = app.status == ApprovalStatus.approved;
                return Card(
                  color: Colors.white,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    title: Text(
                      '${app.fullName} (${app.applicationId})',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: kNavy),
                    ),
                    subtitle: Text(
                      'Account: ${app.accountName} • ${app.accountPhone} • \$${app.loanAmountUsd.toStringAsFixed(2)}',
                    ),
                    trailing: Text(
                      statusLabel(app.status),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isApproved ? kGreen : kNavy,
                      ),
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ApplicantDetailScreen(
                            record: app,
                            onStatusUpdated: () {
                              setState(() {});
                              widget.onDecisionChanged();
                            },
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }
}

class ApplicantDetailScreen extends StatefulWidget {
  final LoanApplicationRecord record;
  final VoidCallback onStatusUpdated;

  const ApplicantDetailScreen({
    super.key,
    required this.record,
    required this.onStatusUpdated,
  });

  @override
  State<ApplicantDetailScreen> createState() => _ApplicantDetailScreenState();
}

class _ApplicantDetailScreenState extends State<ApplicantDetailScreen> {
  void _setStatus(ApprovalStatus nextStatus) {
    setState(() {
      widget.record.status = nextStatus;
    });
    widget.onStatusUpdated();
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
            _sectionCard('Page 1: Personal & Contact', [
              'Full Name: ${r.fullName}',
              'Date of Birth: ${r.dateOfBirth}',
              'Gender: ${r.gender}',
              'Phone Number: ${r.phoneNumber}',
              'Email: ${r.email}',
              'Country: ${r.country}',
              'City: ${r.city}',
              'Postal Code: ${r.postalCode}',
            ]),
            _sectionCard('Page 2: Employment, Income & Emergency Contact', [
              'Employment Status: ${r.employmentStatus}',
              'Employer / Business: ${r.employerOrBusiness}',
              'Monthly Income: \$${r.monthlyIncome}',
              'Emergency Contact Name: ${r.emergencyContactName}',
              'Emergency Contact Phone: ${r.emergencyContactPhone}',
              'Relationship: ${r.relationship}',
            ]),
            _sectionCard('Page 3: Loan & Active Bank Account', [
              'Loan Amount: \$${r.loanAmountUsd.toStringAsFixed(2)}',
              'Duration: ${r.durationDays} days',
              'Loan Purpose: ${r.loanPurpose}',
              'Bank Country: ${r.bankCountry}',
              'Bank Name: ${r.bankName}',
              'Account Holder Name: ${r.accountHolderName}',
              'Account Number / IBAN: ${r.accountNumberOrIban}',
              'SWIFT / BIC / Routing: ${r.swiftOrRouting}',
            ]),
            _sectionCard('Page 4: ID & Selfie Verification', [
              'ID Type: ${r.idType}',
              'Front ID File: ${r.frontIdFileName}',
              'Back ID File: ${r.backIdFileName}',
              'Live Selfie File: ${r.selfieFileName}',
            ]),
            _sectionCard('Page 5: Agreement & PIN', [
              'Agreement Accepted: ${r.agreementAccepted ? 'Yes' : 'No'}',
              '4-Digit PIN Provided: ${r.pinCode.length == 4 ? 'Yes (4 digits)' : 'No'}',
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
