import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// E10-05: la base local del teléfono (SQLite), versionada.
///
/// Para cambiar el esquema:
///   1. sube [version] en 1;
///   2. agrega a [migrations] la entrada `nuevaVersion: (db) async { … }`
///      con los `ALTER TABLE` o la copia de datos necesaria;
///   3. agrega un test en `test/encounter_repository_test.dart` que abra
///      una base de la versión anterior y compruebe que los datos siguen ahí.
///
/// Nunca se edita una migración ya publicada: los teléfonos que ya la corrieron
/// no la volverían a correr.
class LocalDatabase {
  LocalDatabase({
    DatabaseFactory? factory,
    this.path = 'high_five.db',
  }) : _factory = factory ?? databaseFactory;

  /// La que usa la app.
  static final LocalDatabase instance = LocalDatabase();

  static const int version = 2;

  /// Cada versión del esquema y cómo llegar a ella desde la anterior.
  static final Map<int, Future<void> Function(DatabaseExecutor db)>
  migrations = {
    1: (db) async {
      // Sin columna de foto ni de ruta a imagen: la bitácora no guarda fotos (E10-04).
      await db.execute('''
        CREATE TABLE encounters (
          id               INTEGER PRIMARY KEY AUTOINCREMENT,
          match_id         TEXT    NOT NULL UNIQUE,
          happened_at      INTEGER NOT NULL,
          delta_ms         INTEGER NOT NULL,
          country_code     TEXT,
          city             TEXT,
          distance_km      REAL,
          shared_interests TEXT    NOT NULL DEFAULT '[]',
          saw_photo        INTEGER NOT NULL DEFAULT 0
        )
      ''');
      await db.execute(
        'CREATE INDEX encounters_happened_at ON encounters (happened_at DESC)',
      );
    },
    // E11: centros de ciudad para dibujar el mapa. Son opcionales, así que los
    // choques guardados con la versión 1 siguen siendo válidos (quedan en NULL).
    2: (db) async {
      for (final column in ['my_lat', 'my_lon', 'partner_lat', 'partner_lon']) {
        await db.execute('ALTER TABLE encounters ADD COLUMN $column REAL');
      }
    },
  };

  final DatabaseFactory _factory;

  /// Nombre del archivo, o `inMemoryDatabasePath` en los tests.
  final String path;

  Future<Database>? _opening;

  Future<Database> get database => _opening ??= _open().catchError((
    Object error,
  ) {
    // Si falla, el próximo intento vuelve a probar en vez de quedarse con el error.
    _opening = null;
    throw error;
  });

  Future<Database> _open() async {
    final fullPath = path == inMemoryDatabasePath
        ? path
        : p.join(await _factory.getDatabasesPath(), path);

    return _factory.openDatabase(
      fullPath,
      options: OpenDatabaseOptions(
        version: version,
        onCreate: (db, newVersion) => migrate(db, 0, newVersion),
        onUpgrade: migrate,
      ),
    );
  }

  /// Corre en orden las migraciones entre [from] (excluida) y [to] (incluida).
  static Future<void> migrate(DatabaseExecutor db, int from, int to) async {
    for (var v = from + 1; v <= to; v++) {
      final step = migrations[v];
      if (step == null) {
        throw StateError('Falta la migración a la versión $v de la base local.');
      }
      await step(db);
    }
  }

  Future<void> close() async {
    final opening = _opening;
    _opening = null;
    if (opening != null) await (await opening).close();
  }
}
