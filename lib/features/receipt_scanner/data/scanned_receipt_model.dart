class ScannedReceiptItem {
  final String name;
  final int quantity;
  final int price;

  ScannedReceiptItem({
    required this.name,
    required this.quantity,
    required this.price,
  });

  factory ScannedReceiptItem.fromJson(Map<String, dynamic> json) {
    return ScannedReceiptItem(
      name: json['name']?.toString() ?? 'Item',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      price: (json['price'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'quantity': quantity,
    'price': price,
  };
}

class ScannedReceipt {
  final String merchantName;
  final DateTime transactionDate;
  final String category;
  final int totalAmount;
  final List<ScannedReceiptItem> items;
  final String? notes;

  ScannedReceipt({
    required this.merchantName,
    required this.transactionDate,
    required this.category,
    required this.totalAmount,
    required this.items,
    this.notes,
  });

  factory ScannedReceipt.fromJson(Map<String, dynamic> json) {
    final itemsList =
        (json['items'] as List<dynamic>?)
            ?.map((e) => ScannedReceiptItem.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];

    return ScannedReceipt(
      merchantName: json['merchantName']?.toString() ?? 'Toko / Warung',
      transactionDate:
          DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      category: json['category']?.toString() ?? 'Lainnya',
      totalAmount: (json['totalAmount'] as num?)?.toInt() ?? 0,
      items: itemsList,
      notes: json['notes']?.toString(),
    );
  }
}
