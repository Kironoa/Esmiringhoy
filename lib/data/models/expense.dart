class Expense {
  final String id;
  String description;
  double amount;
  String category;
  DateTime date;
  String? paidBy;
  String? note;
  String? receiptImage;
  String? planId;

  Expense({
    required this.id,
    required this.description,
    required this.amount,
    required this.category,
    required this.date,
    this.paidBy,
    this.note,
    this.receiptImage,
    this.planId,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'description': description,
    'amount': amount,
    'category': category,
    'date': date.millisecondsSinceEpoch,
    'paid_by': paidBy,
    'note': note,
    'receipt_image': receiptImage,
    'plan_id': planId,
  };

  factory Expense.fromMap(Map<String, Object?> m) => Expense(
    id: m['id'] as String,
    description: m['description'] as String,
    amount: (m['amount'] as num).toDouble(),
    category: m['category'] as String,
    date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
    paidBy: m['paid_by'] as String?,
    note: m['note'] as String?,
    receiptImage: m['receipt_image'] as String?,
    planId: m['plan_id'] as String?,
  );
}
