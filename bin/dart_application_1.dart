import 'dart:io';
import 'dart:math';

enum CellState { empty, ship, miss, hit, sunk, blocked }

class Coord {
  final int r, c; // 0-based
  Coord(this.r, this.c);
  @override
  String toString() {
    return '(${String.fromCharCode(65 + r)}${c + 1})';
  }
}

class Ship {
  final int size;
  final List<Coord> coords = [];
  bool get isSunk => coords.every((c) => _boardState[c.r][c.c] == CellState.sunk);

  // We'll hold a reference to board state via static trick (set when ship added)
  static late List<List<CellState>> _boardState;

  Ship(this.size);

  int hits() {
    int h = 0;
    for (var p in coords) {
      if (_boardState[p.r][p.c] == CellState.hit || _boardState[p.r][p.c] == CellState.sunk) h++;
    }
    return h;
  }
}

class Board {
  final int rows;
  final int cols;
  final List<List<CellState>> grid;
  final List<Ship> ships = [];

  Board({this.rows = 10, this.cols = 10})
      : grid = List.generate(10, (_) => List.generate(10, (_) => CellState.empty));

  void clear() {
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        grid[r][c] = CellState.empty;
      }
    }
    ships.clear();
  }

  bool inBounds(int r, int c) => r >= 0 && r < rows && c >= 0 && c < cols;

  bool canPlaceShip(int r, int c, int size, bool horizontal) {
    for (int i = 0; i < size; i++) {
      int rr = r + (horizontal ? 0 : i);
      int cc = c + (horizontal ? i : 0);
      if (!inBounds(rr, cc)) return false;
      if (grid[rr][cc] != CellState.empty) return false;
      // check neighbours to avoid adjacent placement
      for (int dr = -1; dr <= 1; dr++) {
        for (int dc = -1; dc <= 1; dc++) {
          int nr = rr + dr, nc = cc + dc;
          if (inBounds(nr, nc) && grid[nr][nc] == CellState.ship) return false;
        }
      }
    }
    return true;
  }

  bool placeShip(int r, int c, int size, bool horizontal) {
    if (!canPlaceShip(r, c, size, horizontal)) return false;
    var ship = Ship(size);
    Ship._boardState = grid;
    for (int i = 0; i < size; i++) {
      int rr = r + (horizontal ? 0 : i);
      int cc = c + (horizontal ? i : 0);
      grid[rr][cc] = CellState.ship;
      ship.coords.add(Coord(rr, cc));
    }
    ships.add(ship);
    return true;
  }

  void autoPlaceAll(List<int> sizes, Random rng) {
    clear();
    for (int s in sizes) {
      bool placed = false;
      int attempts = 0;
      while (!placed && attempts < 1000) {
        attempts++;
        bool horiz = rng.nextBool();
        int r = rng.nextInt(rows);
        int c = rng.nextInt(cols);
        if (placeShip(r, c, s, horiz)) placed = true;
      }
      if (!placed) {
        // fallback: reset and try from scratch
        clear();
        autoPlaceAll(sizes, rng);
        return;
      }
    }
  }

  /// Применить выстрел по клетке. Возвращает сообщение о результате.
  String fireAt(int r, int c) {
    if (!inBounds(r, c)) return 'Неверные координаты.';
    var state = grid[r][c];
    if (state == CellState.miss || state == CellState.hit || state == CellState.sunk || state == CellState.blocked) {
      return 'Эта клетка уже обстреляна.';
    }
    if (state == CellState.empty) {
      grid[r][c] = CellState.miss;
      return 'Мимо.';
    }
    if (state == CellState.ship) {
      grid[r][c] = CellState.hit;
      var ship = ships.firstWhere((s) => s.coords.any((p) => p.r == r && p.c == c));
      if (ship.hits() == ship.size) {
        // пометить корабль как потопленный
        for (var p in ship.coords) {
          grid[p.r][p.c] = CellState.sunk;
        }
        // пометить вокруг как blocked (мимо)
        for (var p in ship.coords) {
          for (int dr = -1; dr <= 1; dr++) {
            for (int dc = -1; dc <= 1; dc++) {
              int nr = p.r + dr, nc = p.c + dc;
              if (inBounds(nr, nc) && grid[nr][nc] == CellState.empty) {
                grid[nr][nc] = CellState.blocked;
              }
            }
          }
        }
        return 'Попадание! Корабль потоплен (размер ${ship.size}).';
      } else {
        return 'Попадание!';
      }
    }
    return 'Неизвестное состояние.';
  }

  bool allShipsSunk() {
    return ships.every((s) => s.hits() == s.size);
  }

  void printVisible({bool reveal = false, String title = ''}) {
    // Строка заголовка
    if (title.isNotEmpty) print('--- $title ---');
    // header numbers
    stdout.write('   ');
    for (int c = 0; c < cols; c++) {
      stdout.write('${(c + 1).toString().padLeft(3)}');
    }
    print('');
    for (int r = 0; r < rows; r++) {
      stdout.write(' ${String.fromCharCode(65 + r)} ');
      for (int c = 0; c < cols; c++) {
        String ch;
        var s = grid[r][c];
        if (s == CellState.empty) ch = ' . ';
        else if (s == CellState.ship) ch = reveal ? ' S ' : ' . ';
        else if (s == CellState.miss) ch = ' o ';
        else if (s == CellState.hit) ch = ' X ';
        else if (s == CellState.sunk) ch = ' # ';
        else if (s == CellState.blocked) ch = reveal ? ' · ' : ' o ';
        else ch = ' ? ';
        stdout.write(ch);
      }
      print('');
    }
  }
}

class Player {
  final String name;
  final Board board;
  int shots = 0;
  int hits = 0;
  int misses = 0;
  int sunk = 0;

  Player(this.name, this.board);

  void stats() {
    print('Игрок: $name | Выстрелов: $shots | Попаданий: $hits | Промахов: $misses | Потоплено: $sunk');
  }
}

class AI {
  final Random rng = Random();
  final Board enemyBoard;
  final Set<String> tried = {};
  // hunt/target state
  bool targeting = false;
  final List<Coord> targetQueue = [];
  final List<Coord> hitStack = [];

  AI(this.enemyBoard);

  String _key(int r, int c) => '${r}_$c';

  /// Возвращает координаты следующего хода
  Coord nextMove() {
    // если есть точки в очереди (целевая атака), взять первую
    while (targetQueue.isNotEmpty) {
      var cand = targetQueue.removeAt(0);
      if (!enemyBoard.inBounds(cand.r, cand.c)) continue;
      if (tried.contains(_key(cand.r, cand.c))) continue;
      return cand;
    }

    // если в режиме target, но очередь пустая, можно генерировать вокруг последнего хита
    if (targeting && hitStack.isNotEmpty) {
      var last = hitStack.last;
      var deltas = [
        Coord(last.r - 1, last.c),
        Coord(last.r + 1, last.c),
        Coord(last.r, last.c - 1),
        Coord(last.r, last.c + 1)
      ];
      deltas.shuffle(rng);
      for (var d in deltas) {
        if (enemyBoard.inBounds(d.r, d.c) && !tried.contains(_key(d.r, d.c))) return d;
      }
    }

    // иначе случай
    while (true) {
      int r = rng.nextInt(enemyBoard.rows);
      int c = rng.nextInt(enemyBoard.cols);
      if (!tried.contains(_key(r, c)) && enemyBoard.grid[r][c] != CellState.blocked) {
        return Coord(r, c);
      }
    }
  }

  void recordResult(Coord coord, String result) {
    tried.add(_key(coord.r, coord.c));
    if (result.startsWith('Попадание')) {
      // переключиться в режим target
      targeting = true;
      hitStack.add(coord);
      // добавить соседей в очередь
      var cand = [
        Coord(coord.r - 1, coord.c),
        Coord(coord.r + 1, coord.c),
        Coord(coord.r, coord.c - 1),
        Coord(coord.r, coord.c + 1)
      ];
      cand.shuffle(rng);
      for (var p in cand) {
        if (enemyBoard.inBounds(p.r, p.c) && !tried.contains(_key(p.r, p.c))) {
          targetQueue.add(p);
        }
      }
    } else if (result.contains('потоплен') || result.contains('Потоплен') || result.contains('потоплен')) {
      // если потоплен — очистить очередь и стек (начать новое охотничье состояние)
      targeting = false;
      targetQueue.clear();
      hitStack.clear();
    } else {
      // промах — ничего не делаем
    }
  }
}

Coord? parseCoord(String input, int rows, int cols) {
  input = input.trim().toUpperCase();
  // форматы: A5, 5A, A10, 10A
  RegExp r1 = RegExp(r'^([A-J])\s*([1-9][0-9]?)$');
  RegExp r2 = RegExp(r'^([1-9][0-9]?)\s*([A-J])$');
  RegExp r3 = RegExp(r'^([A-J])([1-9][0-9]?)$'); // fallback
  RegExp r4 = RegExp(r'^([1-9][0-9]?)$'); // только число (колонка) - не используем
  Match? m;
  if ((m = r1.firstMatch(input)) != null) {
    int r = m!.group(1)!.codeUnitAt(0) - 'A'.codeUnitAt(0);
    int c = int.parse(m.group(2)!) - 1;
    if (r >= 0 && r < rows && c >= 0 && c < cols) return Coord(r, c);
  } else if ((m = r2.firstMatch(input)) != null) {
    int r = m!.group(2)!.codeUnitAt(0) - 'A'.codeUnitAt(0);
    int c = int.parse(m.group(1)!) - 1;
    if (r >= 0 && r < rows && c >= 0 && c < cols) return Coord(r, c);
  } else if ((m = r3.firstMatch(input)) != null) {
    int r = m!.group(1)!.codeUnitAt(0) - 'A'.codeUnitAt(0);
    int c = int.parse(m.group(2)!) - 1;
    if (r >= 0 && r < rows && c >= 0 && c < cols) return Coord(r, c);
  } else if ((m = r4.firstMatch(input)) != null) {
    // только число - неполный ввод
    return null;
  }
  return null;
}

void printIntro() {
  print('''
Добро пожаловать в Морской бой (консольная версия)!
Формат координат: A1 - J10 (или 1A, 10A допустимы).
Команды: 'exit' чтобы выйти, 'replay' — начать заново после завершения игры.
''');
}

String yesNoPrompt(String prompt) {
  while (true) {
    stdout.write('$prompt (y/n): ');
    var s = stdin.readLineSync();
    if (s == null) continue;
    s = s.trim().toLowerCase();
    if (s == 'y' || s == 'yes' || s == 'д' || s == 'да') return 'y';
    if (s == 'n' || s == 'no' || s == 'н' || s == 'нет') return 'n';
    print('Пожалуйста, введите y (да) или n (нет).');
  }
}

void manualPlace(Player player) {
  var board = player.board;
  var shipSizes = [4, 3, 3, 2, 2, 2, 1, 1, 1, 1]; // классическая конфигурация
  print('\n${player.name}, ручная расстановка кораблей.');
  board.printVisible(reveal: true, title: 'Ваше поле (показываются корабли)');
  for (int size in shipSizes) {
    while (true) {
      print('Размещаем корабль размером $size.');
      stdout.write('Введите начальную клетку (например A1): ');
      var s = stdin.readLineSync();
      if (s == null) continue;
      if (s.trim().toLowerCase() == 'exit') exit(0);
      var start = parseCoord(s, board.rows, board.cols);
      if (start == null) {
        print('Неверный ввод. Попробуйте снова.');
        continue;
      }
      if (size > 1) {
        stdout.write('Горизонтально? (y/n): ');
        var h = stdin.readLineSync();
        bool horiz = (h != null && (h.trim().toLowerCase() == 'y' || h.trim().toLowerCase() == 'д'));
        if (board.placeShip(start.r, start.c, size, horiz)) {
          board.printVisible(reveal: true, title: 'Ваше поле');
          break;
        } else {
          print('Нельзя поместить корабль в указанное место. Попробуйте другое.');
        }
      } else {
        // size == 1, направление не важна
        if (board.placeShip(start.r, start.c, 1, true)) {
          board.printVisible(reveal: true, title: 'Ваше поле');
          break;
        } else {
          print('Нельзя поместить корабль в указанное место. Попробуйте другое.');
        }
      }
    }
  }
  print('Расстановка завершена.');
}

void playGame() {
  printIntro();
  final rng = Random();
  final shipSizes = [4, 3, 3, 2, 2, 2, 1, 1, 1, 1];

  // Выбор режима
  print('Выберите режим: 1 - Игрок vs AI, 2 - Игрок vs Игрок');
  int mode = 1;
  while (true) {
    stdout.write('Ваш выбор (1/2): ');
    var s = stdin.readLineSync();
    if (s == null) continue;
    if (s.trim() == '1') {
      mode = 1;
      break;
    } else if (s.trim() == '2') {
      mode = 2;
      break;
    } else {
      print('Неверный выбор.');
    }
  }

  stdout.write('Имя первого игрока: ');
  var name1 = stdin.readLineSync()?.trim();
  if (name1 == null || name1.isEmpty) name1 = 'Игрок 1';

  String name2;
  if (mode == 1) {
    name2 = 'Компьютер';
  } else {
    stdout.write('Имя второго игрока: ');
    name2 = stdin.readLineSync()?.trim() ?? 'Игрок 2';
    if (name2.isEmpty) name2 = 'Игрок 2';
  }

  var board1 = Board();
  var board2 = Board();
  var p1 = Player(name1, board1);
  var p2 = Player(name2, board2);

  // Расстановка: вручную или случайно
  String choice = yesNoPrompt('Игрок $name1: разместить свои корабли вручную?');
  if (choice == 'y') {
    manualPlace(p1);
  } else {
    board1.autoPlaceAll(shipSizes, rng);
    print('${p1.name}: корабли размещены случайно.');
    board1.printVisible(reveal: true, title: '${p1.name} (раскрыто)');
  }

  // Второй игрок
  if (mode == 2) {
    String c2 = yesNoPrompt('Игрок $name2: разместить корабли вручную?');
    if (c2 == 'y') {
      manualPlace(p2);
    } else {
      board2.autoPlaceAll(shipSizes, rng);
      print('${p2.name}: корабли размещены случайно.');
      board2.printVisible(reveal: true, title: '${p2.name} (раскрыто)');
    }
  } else {
    // AI auto place
    board2.autoPlaceAll(shipSizes, rng);
    print('Компьютер разместил свои корабли.');
  }

  AI? ai;
  if (mode == 1) ai = AI(board1); // AI будет стрелять по board1 (если играет против игрока)

  // Игровой цикл
  Player current = p1;
  Player opponent = p2;
  bool isCurrentAI = false;
  if (mode == 1) isCurrentAI = (current.name == 'Компьютер');

  while (true) {
    print('\n--- Ход: ${current.name} ---');
    // Показать поля: свой (раскрыт), вражеский (скрыт)
    print('Ваше поле:');
    current.board.printVisible(reveal: true, title: '${current.name}');
    print('Поле противника (скрыто):');
    opponent.board.printVisible(reveal: false, title: 'Противник');

    // Сделать ход
    Coord? coord;
    if (mode == 1 && opponent.name == 'Компьютер') {
      // Игрок стреляет по компьютеру
      // пользователь вводит координаты как обычно
      while (coord == null) {
        stdout.write('${current.name}, введите координату (или "exit"): ');
        var s = stdin.readLineSync();
        if (s == null) continue;
        if (s.trim().toLowerCase() == 'exit') {
          print('Игра прервана пользователем.');
          exit(0);
        }
        coord = parseCoord(s, opponent.board.rows, opponent.board.cols);
        if (coord == null) {
          print('Неверный ввод. Пример: A5. Попробуйте снова.');
        }
      }
      var result = opponent.board.fireAt(coord.r, coord.c);
      current.shots++;
      if (result.startsWith('Попадание') || result.contains('потоплен') || result.contains('Потоплен')) {
        current.hits++;
        if (result.contains('потоплен') || result.contains('Потоплен')) current.sunk++;
      } else {
        current.misses++;
      }
      print('${current.name} -> ${String.fromCharCode(65 + coord.r)}${coord.c + 1}: $result');
      // Проверка победы
      if (opponent.board.allShipsSunk()) {
        print('\nИгрок ${current.name} победил!');
        current.stats();
        opponent.stats();
        break;
      }

      // Ход компьютера
      print('\n--- Ход: ${opponent.name} ---');
      var aiPlayer = AI(p1.board); // AI стреляют по p1.board
      // если хотим сохранить состояние AI между ходами, можно вынести AI выше. Для простоты — сохраним в переменной ai.
      if (ai == null) ai = AI(p1.board);
      var move = ai.nextMove();
      var result2 = p1.board.fireAt(move.r, move.c);
      ai.recordResult(move, result2);
      p2.shots++;
      if (result2.startsWith('Попадание') || result2.contains('потоплен') || result2.contains('Потоплен')) {
        p2.hits++;
        if (result2.contains('потоплен') || result2.contains('Потоплен')) p2.sunk++;
        print('Компьютер -> ${String.fromCharCode(65 + move.r)}${move.c + 1}: $result2');
        // если попал — компьютер ходит снова (повтор хода)
        if (p1.board.allShipsSunk()) {
          print('\nКомпьютер победил!');
          p2.stats();
          p1.stats();
          break;
        }
        // если попал — оставим ход компьютера (в этом цикле он уже ходил), затем вернёмся к игроку
      } else {
        p2.misses++;
        print('Компьютер -> ${String.fromCharCode(65 + move.r)}${move.c + 1}: $result2');
      }
    } else if (mode == 2) {
      // PvP режим: каждый игрок вводит координату
      while (coord == null) {
        stdout.write('${current.name}, введите координату для выстрела по ${opponent.name}: ');
        var s = stdin.readLineSync();
        if (s == null) continue;
        if (s.trim().toLowerCase() == 'exit') {
          print('Игра прервана пользователем.');
          exit(0);
        }
        coord = parseCoord(s, opponent.board.rows, opponent.board.cols);
        if (coord == null) {
          print('Неверный ввод. Попробуйте, например A7.');
        }
      }
      var result = opponent.board.fireAt(coord.r, coord.c);
      current.shots++;
      if (result.startsWith('Попадание') || result.contains('потоплен') || result.contains('Потоплен')) {
        current.hits++;
        if (result.contains('потоплен') || result.contains('Потоплен')) current.sunk++;
      } else {
        current.misses++;
      }
      print('${current.name} -> ${String.fromCharCode(65 + coord.r)}${coord.c + 1}: $result');
      if (opponent.board.allShipsSunk()) {
        print('\nИгрок ${current.name} победил!');
        current.stats();
        opponent.stats();
        break;
      }
      // смена игрока
      var tmp = current;
      current = opponent;
      opponent = tmp;
    } else {
      print('Неожиданная ветка логики.');
      break;
    }
  }

  // Игра окончена: показать оба поля и статистику
  print('\n--- Финал ---');
  print('${p1.name} поле (раскрыто):');
  p1.board.printVisible(reveal: true, title: p1.name);
  print('${p2.name} поле (раскрыто):');
  p2.board.printVisible(reveal: true, title: p2.name);
  p1.stats();
  p2.stats();
}

void main() {
  while (true) {
    playGame();
    var r = yesNoPrompt('Хотите сыграть ещё раз?');
    if (r == 'n') {
      print('Спасибо за игру! До свидания.');
      break;
    }
  }
}
