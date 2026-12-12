import 'package:uuid/uuid.dart';

/// 一笔账单。
/// ownerKey 是记账人的设备标识：等于本机标识就是「我」记的，否则是「TA」记的（只读）。
/// ownerAvatar 是记账人当时的头像 emoji，随账单一起同步给对方，对方列表里能看到是谁记的。
class Bill {
  final String id;          // 全局唯一编号，同步去重靠它
  final double amount;      // 金额
  final String category;    // 分类
  final String note;        // 备注
  final int date;           // 消费日期（毫秒时间戳）
  final String ownerKey;    // 记账人设备标识
  final String ownerAvatar; // 记账人头像（emoji）
  final int createdAt;      // 创建时间
  final int updatedAt;      // 最后修改时间，同步冲突时取更大的
  final int deleted;        // 0=正常 1=已删除（墓碑，防止同步后又被“复活”）

  const Bill({
    required this.id,
    required this.amount,
    required this.category,
    required this.note,
    required this.date,
    required this.ownerKey,
    this.ownerAvatar = '🙂',
    required this.createdAt,
    required this.updatedAt,
    required this.deleted,
  });

  /// 新建一笔账单（不是从数据库/网络来的）。
  factory Bill.create({
    required double amount,
    required String category,
    required String note,
    required DateTime date,
    required String ownerKey,
    String ownerAvatar = '🙂',
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return Bill(
      id: const Uuid().v4(),
      amount: amount,
      category: category,
      note: note,
      date: date.millisecondsSinceEpoch,
      ownerKey: ownerKey,
      ownerAvatar: ownerAvatar,
      createdAt: now,
      updatedAt: now,
      deleted: 0,
    );
  }

  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(date);

  /// 生成副本，只改传入的字段（用于编辑、删除）。
  Bill copyWith({
    double? amount,
    String? category,
    String? note,
    DateTime? date,
    int? updatedAt,
    int? deleted,
  }) {
    return Bill(
      id: id,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      note: note ?? this.note,
      date: date?.millisecondsSinceEpoch ?? this.date,
      ownerKey: ownerKey,
      ownerAvatar: ownerAvatar,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'amount': amount,
        'category': category,
        'note': note,
        'date': date,
        'ownerKey': ownerKey,
        'ownerAvatar': ownerAvatar,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'deleted': deleted,
      };

  factory Bill.fromMap(Map<String, dynamic> m) => Bill(
        id: m['id'] as String,
        amount: (m['amount'] as num).toDouble(),
        category: m['category'] as String,
        note: m['note'] as String? ?? '',
        date: m['date'] as int,
        ownerKey: m['ownerKey'] as String,
        ownerAvatar: m['ownerAvatar'] as String? ?? '🙂',
        createdAt: m['createdAt'] as int,
        updatedAt: m['updatedAt'] as int,
        deleted: m['deleted'] as int? ?? 0,
      );

  // 网络传输直接用同一份 Map 结构，保证两端字段一致。
  Map<String, dynamic> toJson() => toMap();
  factory Bill.fromJson(Map<String, dynamic> j) => Bill.fromMap(j);
}
