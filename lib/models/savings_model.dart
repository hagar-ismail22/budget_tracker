class Savings {
  double amount;         // إجمالي المبلغ المدخر
  DateTime lastUpdated;

  Savings({this.amount = 0.0, required this.lastUpdated});

  Map<String, dynamic> toJson() => {
        'amount': amount,
        'lastUpdated': lastUpdated.toIso8601String(),
      };

  factory Savings.fromJson(Map<String, dynamic> json) => Savings(
        amount: (json['amount'] as num).toDouble(),
        lastUpdated: DateTime.parse(json['lastUpdated']),
      );
}