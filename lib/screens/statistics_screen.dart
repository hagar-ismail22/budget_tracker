import 'package:flutter/material.dart';
import '../models/expense_model.dart';

class StatisticsScreen extends StatelessWidget {
  final List<Expense> expenses;

  const StatisticsScreen({Key? key, required this.expenses}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // تحليل البيانات
    final Map<String, double> categoryTotal = {};
    final Map<String, int> categoryCount = {};

    for (var expense in expenses) {
      categoryTotal[expense.reason] =
          (categoryTotal[expense.reason] ?? 0) + expense.amount;
      categoryCount[expense.reason] = (categoryCount[expense.reason] ?? 0) + 1;
    }

    // ترتيب الفئات حسب المبلغ الإجمالي (أعلى أولاً)
    final sortedByAmount = categoryTotal.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // أكثر الفئات تكراراً
    final sortedByCount = categoryCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // أعلى 5 فئات إنفاقاً
    final topCategories = sortedByAmount.take(5).toList();

    // إجمالي المصروفات
    final totalExpenses = expenses.fold(0.0, (sum, e) => sum + e.amount);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E17),
      appBar: AppBar(
        title: const Text(
          'Expense Statistics',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: expenses.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.bar_chart,
                    size: 80,
                    color: Colors.white.withOpacity(0.2),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No expenses recorded yet',
                    style: TextStyle(color: Colors.white.withOpacity(0.5)),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // بطاقة الإجمالي
                  _buildTotalCard(totalExpenses, expenses.length),
                  const SizedBox(height: 20),

                  // قسم التوزيع النسبي (بدلاً من الرسم الدائري)
                  if (topCategories.isNotEmpty) ...[
                    _buildSectionTitle('Spending Distribution'),
                    const SizedBox(height: 12),
                    _buildPercentageList(topCategories, totalExpenses),
                    const SizedBox(height: 24),
                  ],

                  // أكثر الفئات تكراراً
                  if (sortedByCount.isNotEmpty) ...[
                    _buildSectionTitle('Most Frequent Reasons'),
                    const SizedBox(height: 12),
                    _buildTopList(sortedByCount, isByAmount: false),
                    const SizedBox(height: 24),
                  ],

                  // أعلى الفئات إنفاقاً
                  if (sortedByAmount.isNotEmpty) ...[
                    _buildSectionTitle('Highest Spending Categories'),
                    const SizedBox(height: 12),
                    _buildTopList(sortedByAmount, isByAmount: true),
                    const SizedBox(height: 24),
                  ],

                  // شريط مقارنة (بديل البار تشارت)
                  if (topCategories.isNotEmpty) ...[
                    _buildSectionTitle('Spending Comparison (Top 5)'),
                    const SizedBox(height: 12),
                    _buildComparisonBars(topCategories),
                    const SizedBox(height: 16),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildTotalCard(double total, int count) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          const Text(
            'Total Expenses',
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            '\$${total.toStringAsFixed(2)}',
            style: const TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.bold,
              color: Color(0xFFF97316),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Based on $count ${count == 1 ? 'transaction' : 'transactions'}',
            style: TextStyle(
              color: Colors.white.withOpacity(0.5),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: Colors.white,
      ),
    );
  }

  // قائمة النسب المئوية مع أشرطة تقدم
  Widget _buildPercentageList(
    List<MapEntry<String, double>> data,
    double total,
  ) {
    return Column(
      children: data.map((entry) {
        double percentage = (entry.value / total) * 100;
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    entry.key,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    '${percentage.toStringAsFixed(1)}%',
                    style: const TextStyle(
                      color: Color(0xFFF97316),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value: percentage / 100,
                backgroundColor: Colors.white.withOpacity(0.1),
                color: _getColor(data.indexOf(entry)),
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // قائمة أعلى الفئات (تكراراً أو إنفاقاً)
  Widget _buildTopList(
    List<MapEntry<String, dynamic>> data, {
    required bool isByAmount,
  }) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: data.length > 5 ? 5 : data.length,
      itemBuilder: (context, index) {
        final item = data[index];
        final value = isByAmount
            ? (item.value as double)
            : (item.value as int).toDouble();
        final displayValue = isByAmount
            ? '\$${value.toStringAsFixed(2)}'
            : '${value.toInt()} times';

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _getColor(index).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _getColor(index),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.key,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                displayValue,
                style: TextStyle(
                  color: isByAmount
                      ? const Color(0xFFF97316)
                      : const Color(0xFF60A5FA),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // أشرطة مقارنة بسيطة (بديل البار تشارت)
  Widget _buildComparisonBars(List<MapEntry<String, double>> data) {
    final maxValue = data.fold(
      0.0,
      (max, item) => item.value > max ? item.value : max,
    );

    return Column(
      children: data.map((entry) {
        double widthFactor = entry.value / maxValue;
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    entry.key.length > 12
                        ? '${entry.key.substring(0, 10)}...'
                        : entry.key,
                    style: const TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    '\$${entry.value.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Container(
                height: 24,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: widthFactor,
                  child: Container(
                    decoration: BoxDecoration(
                      color: _getColor(data.indexOf(entry)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Color _getColor(int index) {
    const colors = [
      Color(0xFF3B82F6),
      Color(0xFFEF4444),
      Color(0xFF10B981),
      Color(0xFFF59E0B),
      Color(0xFF8B5CF6),
      Color(0xFFEC4899),
      Color(0xFF06B6D4),
      Color(0xFFF97316),
    ];
    return colors[index % colors.length];
  }
}
