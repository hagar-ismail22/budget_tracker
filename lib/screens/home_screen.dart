// lib/screens/home_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../services/api_service.dart';
import '../models/expense_model.dart';
import '../models/savings_model.dart';
import 'expenses_log_screen.dart';
import 'settings_screen.dart';
import 'statistics_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ApiService _apiService = ApiService();
  Map<String, dynamic>? _userData;
  bool _isLoading = true;
  String? _error;
  List<Expense> _expenses = [];
  double _totalExpenses = 0.0;
  Savings _savings = Savings(lastUpdated: DateTime.now());

  String get _baseUrl => dotenv.env['API_BASE_URL'] ?? 'http://localhost:4000';

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadExpensesLocally();
    _loadSavings();
  }

  // تحميل المصروفات من SharedPreferences
  Future<void> _loadExpensesLocally() async {
    final prefs = await SharedPreferences.getInstance();
    final String? expensesJson = prefs.getString('expenses');
    if (expensesJson != null) {
      List<dynamic> decoded = jsonDecode(expensesJson);
      setState(() {
        _expenses = decoded.map((e) => Expense.fromJson(e)).toList();
        _totalExpenses = _expenses.fold(0.0, (sum, e) => sum + e.amount);
      });
    }
  }

  // حفظ المصروفات
  Future<void> _saveExpensesLocally() async {
    final prefs = await SharedPreferences.getInstance();
    final String encoded = jsonEncode(
      _expenses.map((e) => e.toJson()).toList(),
    );
    await prefs.setString('expenses', encoded);
    setState(() {
      _totalExpenses = _expenses.fold(0.0, (sum, e) => sum + e.amount);
    });
  }

  // تحميل الادخار
  Future<void> _loadSavings() async {
    final prefs = await SharedPreferences.getInstance();
    final String? savingsJson = prefs.getString('savings');
    if (savingsJson != null) {
      final Map<String, dynamic> decoded = jsonDecode(savingsJson);
      setState(() {
        _savings = Savings.fromJson(decoded);
      });
    } else {
      _savings = Savings(amount: 0.0, lastUpdated: DateTime.now());
      await _saveSavings();
    }
  }

  // حفظ الادخار
  Future<void> _saveSavings() async {
    final prefs = await SharedPreferences.getInstance();
    _savings.lastUpdated = DateTime.now();
    await prefs.setString('savings', jsonEncode(_savings.toJson()));
  }

  // إضافة مصروف جديد (عادي أو متكرر)
  Future<void> _addExpense({
    required String reason,
    required double totalAmount,
    bool isRecurring = false,
    double? dailyAmount,
    int? numberOfDays,
  }) async {
    final newExpense = Expense(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      reason: reason,
      amount: totalAmount,
      date: DateTime.now(),
      isRecurring: isRecurring,
      dailyAmount: dailyAmount,
      numberOfDays: numberOfDays,
    );
    setState(() {
      _expenses.add(newExpense);
    });
    await _saveExpensesLocally();
  }

  // حذف مصروف
  Future<void> _deleteExpense(Expense expense) async {
    setState(() {
      _expenses.removeWhere((e) => e.id == expense.id);
    });
    await _saveExpensesLocally();
  }

  // نافذة إضافة مصروف عادي
  Future<void> _showAddNormalExpenseDialog() async {
    final reasonController = TextEditingController();
    final amountController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Add Expense', style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withOpacity(0.1)),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDialogTextField(
                reasonController,
                'Reason',
                Icons.description,
              ),
              const SizedBox(height: 16),
              _buildDialogTextField(
                amountController,
                'Amount (LE)',
                Icons.attach_money,
                isNumber: true,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Color(0xFF94A3B8)),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                final reason = reasonController.text.trim();
                final amount = double.parse(amountController.text.trim());
                if (!_canAfford(amount)) {
                  _showSnackBar('Amount exceeds remaining salary', Colors.red);
                  return;
                }
                _addExpense(reason: reason, totalAmount: amount);
                Navigator.pop(context);
              }
            },
            style: _dialogButtonStyle(),
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  // نافذة إضافة مصروف شهري (متكرر) مع تحديث تلقائي للمجموع
  Future<void> _showAddMonthlyExpenseDialog() async {
    final reasonController = TextEditingController();
    final dailyAmountController = TextEditingController();
    final daysController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          double daily = double.tryParse(dailyAmountController.text) ?? 0;
          int days = int.tryParse(daysController.text) ?? 0;
          double total = daily * days;

          return AlertDialog(
            title: const Text(
              'Monthly Recurring Expense',
              style: TextStyle(color: Colors.white),
            ),
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: Colors.white.withOpacity(0.1)),
            ),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDialogTextField(
                    reasonController,
                    'Reason',
                    Icons.description,
                  ),
                  const SizedBox(height: 16),
                  _buildDialogTextField(
                    dailyAmountController,
                    'Daily Amount (LE)',
                    Icons.calendar_today,
                    isNumber: true,
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 16),
                  _buildDialogTextField(
                    daysController,
                    'Number of Days',
                    Icons.timer,
                    isNumber: true,
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info,
                          color: Color(0xFF60A5FA),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Total will be: ',
                          style: TextStyle(color: Color(0xFF94A3B8)),
                        ),
                        Text(
                          '${total.toStringAsFixed(2)} LE',
                          style: const TextStyle(
                            color: Color(0xFFF97316),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Color(0xFF94A3B8)),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    final reason = reasonController.text.trim();
                    final dailyAmount = double.parse(
                      dailyAmountController.text.trim(),
                    );
                    final days = int.parse(daysController.text.trim());
                    final totalAmount = dailyAmount * days;
                    if (!_canAfford(totalAmount)) {
                      _showSnackBar(
                        'Total amount exceeds remaining salary',
                        Colors.red,
                      );
                      return;
                    }
                    _addExpense(
                      reason: reason,
                      totalAmount: totalAmount,
                      isRecurring: true,
                      dailyAmount: dailyAmount,
                      numberOfDays: days,
                    );
                    Navigator.pop(context);
                  }
                },
                style: _dialogButtonStyle(),
                child: const Text('Add Monthly'),
              ),
            ],
          );
        },
      ),
    );
  }

  // نافذة إدارة الادخار (إيداع وسحب) مع التحقق من الرصيد المتاح عند الإيداع
  Future<void> _showSavingsManagementDialog() async {
    final amountController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text(
              'Manage Savings',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: Colors.white.withOpacity(0.1)),
            ),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Current Savings:',
                          style: TextStyle(color: Color(0xFF94A3B8)),
                        ),
                        Text(
                          '\$${_savings.amount.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: Color(0xFF10B981),
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildDialogTextField(
                    amountController,
                    'Amount (LE)',
                    Icons.attach_money,
                    isNumber: true,
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            if (formKey.currentState!.validate()) {
                              final amount = double.parse(
                                amountController.text.trim(),
                              );
                              if (amount <= 0) {
                                _showSnackBar(
                                  'Amount must be greater than zero',
                                  Colors.red,
                                );
                                return;
                              }
                              // التحقق من وجود رصيد كافٍ في الراتب المتاح
                              if (amount > _availableSalary) {
                                _showSnackBar(
                                  'Insufficient available balance. You only have \$${_availableSalary.toStringAsFixed(2)} available to deposit.',
                                  Colors.red,
                                );
                                return;
                              }
                              setState(() {
                                _savings.amount += amount;
                              });
                              _saveSavings();
                              Navigator.pop(context);
                              _showSnackBar(
                                'Deposited \$${amount.toStringAsFixed(2)} to savings',
                                Colors.green,
                              );
                            }
                          },
                          icon: const Icon(Icons.save, color: Colors.white),
                          label: const Text('Deposit'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            if (formKey.currentState!.validate()) {
                              final amount = double.parse(
                                amountController.text.trim(),
                              );
                              if (amount <= 0) {
                                _showSnackBar(
                                  'Amount must be greater than zero',
                                  Colors.red,
                                );
                                return;
                              }
                              if (amount > _savings.amount) {
                                _showSnackBar(
                                  'Insufficient savings balance',
                                  Colors.red,
                                );
                                return;
                              }
                              setState(() {
                                _savings.amount -= amount;
                              });
                              _saveSavings();
                              Navigator.pop(context);
                              _showSnackBar(
                                'Withdrew \$${amount.toStringAsFixed(2)} from savings',
                                Colors.orange,
                              );
                            }
                          },
                          icon: const Icon(Icons.payment, color: Colors.white),
                          label: const Text('Withdraw'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFF59E0B),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Close',
                  style: TextStyle(color: Color(0xFF94A3B8)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDialogTextField(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool isNumber = false,
    Function(String)? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      style: const TextStyle(color: Colors.white),
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
        filled: true,
        fillColor: const Color(0xFF0F172A),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        prefixIcon: Icon(icon, color: const Color(0xFF60A5FA)),
      ),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return 'Required';
        if (isNumber) {
          if (double.tryParse(v) == null) return 'Invalid number';
          if (double.parse(v) <= 0) return 'Must be > 0';
        }
        return null;
      },
    );
  }

  ButtonStyle _dialogButtonStyle() => ElevatedButton.styleFrom(
    backgroundColor: const Color(0xFF3B82F6),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
  );

  bool _canAfford(double amount) {
    final currentSalary =
        double.tryParse(_userData?['salary']?.toString() ?? '0') ?? 0;
    final remaining = currentSalary - _totalExpenses - _savings.amount;
    return amount <= remaining;
  }

  double get _remainingSalaryBeforeSavings {
    final salary =
        double.tryParse(_userData?['salary']?.toString() ?? '0') ?? 0;
    return salary - _totalExpenses;
  }

  double get _availableSalary {
    final salary =
        double.tryParse(_userData?['salary']?.toString() ?? '0') ?? 0;
    return salary - _totalExpenses - _savings.amount;
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _loadProfile() async {
    if (mounted)
      setState(() {
        _isLoading = true;
        _error = null;
      });
    final result = await _apiService.getProfile();
    if (result.containsKey('data') &&
        result['data']['data'] != null &&
        result['data']['data'] is Map<String, dynamic>) {
      if (mounted)
        setState(() {
          _userData = Map<String, dynamic>.from(result['data']['data']);
          _isLoading = false;
          _error = null;
        });
    } else {
      final errorMessage = result['message'] ?? 'Failed to load profile data';
      if (mounted)
        setState(() {
          _error = errorMessage;
          _isLoading = false;
          _userData = null;
        });
    }
  }

  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Logout',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        content: const Text(
          'Are you sure you want to logout?',
          style: TextStyle(color: Colors.white70),
        ),
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Logout',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (shouldLogout == true) await _logout();
  }

  Future<void> _logout() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );
    try {
      await _apiService.logout();
      if (mounted) {
        Navigator.pop(context);
        Navigator.pushReplacementNamed(context, '/login');
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('accessToken');
        Navigator.pushReplacementNamed(context, '/login');
      }
    }
  }

  String? _getFullImageUrl() {
    final picturePath = _userData?['profilePicture'];
    if (picturePath == null || picturePath.toString().isEmpty) return null;
    String cleanPath = picturePath.toString();
    if (cleanPath.startsWith('/')) cleanPath = cleanPath.substring(1);
    return '$_baseUrl/$cleanPath';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E17),
      appBar: AppBar(
        title: const Text(
          'Dashboard',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 22,
            color: Colors.white,
          ),
        ),
        centerTitle: false,
        elevation: 0,
        backgroundColor: Colors.transparent,
        actions: [
          // أيقونة التقارير الإحصائية
          Container(
            margin: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: const Icon(Icons.analytics, color: Color(0xFFA78BFA)),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => StatisticsScreen(expenses: _expenses),
                  ),
                );
              },
              tooltip: 'Statistics',
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withOpacity(0.05),
                shape: const CircleBorder(),
              ),
            ),
          ),
          // أيقونة الإعدادات
          Container(
            margin: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: const Icon(Icons.settings, color: Color(0xFF94A3B8)),
              onPressed: () {
                if (_userData != null) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SettingsScreen(
                        userData: _userData!,
                        onProfileUpdated: _loadProfile,
                      ),
                    ),
                  );
                }
              },
              tooltip: 'Settings',
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withOpacity(0.05),
                shape: const CircleBorder(),
              ),
            ),
          ),
          // أيقونة سجل المصروفات
          Container(
            margin: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: const Icon(Icons.history, color: Color(0xFF60A5FA)),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ExpensesLogScreen(
                      expenses: _expenses,
                      onDeleteExpense: _deleteExpense,
                    ),
                  ),
                );
              },
              tooltip: 'View all logs',
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withOpacity(0.05),
                shape: const CircleBorder(),
              ),
            ),
          ),
          // أيقونة تسجيل الخروج
          Container(
            margin: const EdgeInsets.only(right: 16),
            child: IconButton(
              icon: const Icon(Icons.logout, color: Color(0xFFEF4444)),
              onPressed: _confirmLogout,
              tooltip: 'Logout',
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withOpacity(0.05),
                shape: const CircleBorder(),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadProfile,
        color: const Color(0xFF3B82F6),
        backgroundColor: const Color(0xFF1E293B),
        child: _buildBody(),
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.extended(
            onPressed: _showAddNormalExpenseDialog,
            icon: const Icon(Icons.add, color: Colors.white),
            label: const Text('Add Expense'),
            backgroundColor: const Color(0xFF3B82F6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            onPressed: _showAddMonthlyExpenseDialog,
            icon: const Icon(Icons.repeat, color: Colors.white),
            label: const Text('Monthly Expense'),
            backgroundColor: const Color(0xFF8B5CF6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            onPressed: _showSavingsManagementDialog,
            icon: const Icon(Icons.savings, color: Colors.white),
            label: const Text('Savings'),
            backgroundColor: const Color(0xFF10B981),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3B82F6)),
              strokeWidth: 3,
            ),
            SizedBox(height: 20),
            Text('Loading profile...', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF7F1D1D).withOpacity(0.3),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline,
                size: 50,
                color: Color(0xFFEF4444),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _error!,
              style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 16),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadProfile,
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3B82F6),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (_userData == null)
      return const Center(
        child: Text('No data available', style: TextStyle(color: Colors.grey)),
      );

    final username = _userData!['username']?.toString() ?? 'User';
    final email = _userData!['email']?.toString() ?? '';
    final originalSalary =
        double.tryParse(_userData!['salary']?.toString() ?? '0') ?? 0;
    final fullImageUrl = _getFullImageUrl();

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        children: [
          // بطاقة البروفايل
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.5),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF3B82F6).withOpacity(0.6),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 55,
                    backgroundColor: const Color(0xFF2D3748),
                    backgroundImage: fullImageUrl != null
                        ? NetworkImage(fullImageUrl)
                        : null,
                    onBackgroundImageError: (_, __) =>
                        debugPrint('Image error'),
                    child: fullImageUrl == null
                        ? const Icon(
                            Icons.person,
                            size: 55,
                            color: Color(0xFF3B82F6),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  username,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  email,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF3B82F6).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(40),
                    border: Border.all(
                      color: const Color(0xFF3B82F6).withOpacity(0.5),
                    ),
                  ),
                  child: const Text(
                    'Pro Member',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF60A5FA),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // بطاقة الراتب والمصاريف والادخار
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3B82F6).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.attach_money,
                        color: Color(0xFF60A5FA),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'Monthly Salary',
                      style: TextStyle(
                        fontSize: 16,
                        color: Color(0xFF94A3B8),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    const Text(
                      '\$',
                      style: TextStyle(fontSize: 28, color: Color(0xFFCBD5E1)),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      originalSalary.toStringAsFixed(2),
                      style: const TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(40),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.trending_up,
                            size: 14,
                            color: Color(0xFF4ADE80),
                          ),
                          SizedBox(width: 4),
                          Text(
                            '+12%',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF4ADE80),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(color: Color(0xFF334155), thickness: 1),
                const SizedBox(height: 12),
                _buildInfoRow(
                  'Total Expenses',
                  '\$${_totalExpenses.toStringAsFixed(2)}',
                  const Color(0xFFF97316),
                ),
                const SizedBox(height: 8),
                _buildInfoRow(
                  'Total Savings',
                  '\$${_savings.amount.toStringAsFixed(2)}',
                  const Color(0xFF10B981),
                ),
                const SizedBox(height: 8),
                _buildInfoRow(
                  'Available Balance',
                  '\$${_availableSalary.toStringAsFixed(2)}',
                  const Color(0xFF4ADE80),
                  bold: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // قسم سريع لآخر المصروفات
          if (_expenses.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Recent Expenses',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ExpensesLogScreen(
                          expenses: _expenses,
                          onDeleteExpense: _deleteExpense,
                        ),
                      ),
                    );
                  },
                  child: const Text(
                    'View All',
                    style: TextStyle(color: Color(0xFF60A5FA)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _expenses.length > 3 ? 3 : _expenses.length,
              itemBuilder: (context, index) {
                final expense = _expenses.reversed.toList()[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        expense.isRecurring ? Icons.repeat : Icons.receipt,
                        color: const Color(0xFF60A5FA),
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              expense.reason,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              '${_formatDate(expense.date)} • ${_formatTime(expense.date)}',
                              style: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '\$${expense.amount.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Color(0xFFF97316),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    String label,
    String value,
    Color valueColor, {
    bool bold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Color(0xFF94A3B8),
            fontSize: 14,
            fontWeight: bold ? FontWeight.w600 : null,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: bold ? 20 : 16,
            fontWeight: bold ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    const days = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    return '${days[date.weekday % 7]}, ${date.day}/${date.month}/${date.year}';
  }

  String _formatTime(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}
