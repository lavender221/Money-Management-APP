import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_management_app/data/local/database.dart';
import 'package:money_management_app/data/repositories/tag_repository.dart';

void main() {
  late AppDatabase db;
  late TagRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = TagRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('add() persists a tag and watchAll() emits it', () async {
    await repo.add(name: '旅遊', color: '#00FF00');

    final tags = await repo.watchAll().first;

    expect(tags, hasLength(1));
    expect(tags.single.name, '旅遊');
    expect(tags.single.color, '#00FF00');
  });

  test('update() renames a tag', () async {
    final tag = await repo.add(name: '旅遊');

    await repo.update(id: tag.id, name: '出差');

    final tags = await repo.watchAll().first;
    expect(tags.single.name, '出差');
  });

  test('delete() removes the tag', () async {
    final tag = await repo.add(name: '旅遊');

    await repo.delete(tag.id);

    final tags = await repo.watchAll().first;
    expect(tags, isEmpty);
  });
}
