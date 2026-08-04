import 'package:drift/drift.dart';

import '../local/database.dart';

class TransactionTagRepository {
  TransactionTagRepository(this._db);

  final AppDatabase _db;

  Stream<List<TransactionTag>> watchAll() {
    return _db.select(_db.transactionTags).watch();
  }

  Future<void> add({required int transactionId, required int tagId}) {
    return _db.into(_db.transactionTags).insert(
          TransactionTagsCompanion.insert(
            transactionId: transactionId,
            tagId: tagId,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }
}
