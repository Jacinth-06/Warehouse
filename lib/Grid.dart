import 'package:flutter/material.dart';
import 'Grid.dart';
import 'ML.dart';
import 'Dashboard.dart';

class WarehouseApp extends StatelessWidget {
  const WarehouseApp({super.key});
  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: GridScreen());
  }
}

/* ----------------------
   Models & helpers
   ---------------------- */

class Robot {
  final String id;
  int row;
  int col;
  Robot({required this.id, required this.row, required this.col});
}

class Point {
  final int row;
  final int col;
  Point(this.row, this.col);
  @override
  String toString() => '($row,$col)';
}

class PathResult {
  final List<Point> path;
  final int distance;
  PathResult(this.path, this.distance);
}

/* ----------------------
   UI + Simulation
   ---------------------- */

class GridScreen extends StatefulWidget {
  const GridScreen({super.key});
  @override
  State<GridScreen> createState() => _GridScreenState();
}

class _GridScreenState extends State<GridScreen> {
  // Grid size
  final int rows = 10;
  final int cols = 12;

  // Static environment
  late List<List<String>> grid; // "", "source", "dest", "obs"
  List<Point> sources = [];
  List<Point> destinations = [];
  List<Point> obstacles = [];

  // Robots (3 robots fixed for this file)
  List<Robot> robots = [];
  String? selectedRobotId;

  // Planning & execution state
  Map<String, List<Point>> plannedPaths = {}; // robotId -> remaining path
  Map<String, String> robotState = {}; // robotId -> status string
  bool missionPaused = false;
  int tickMs = 300;
  int currentTick = 0;
  bool missionRunning = false;

  @override
  void initState() {
    super.initState();
    grid = List.generate(rows, (_) => List.generate(cols, (_) => ""));
  }

  // ----------------------------
  // Utility helpers
  // ----------------------------
  String _pk(Point p) => '${p.row},${p.col}';
  bool _samePoint(Point a, Point b) => a.row == b.row && a.col == b.col;

  Color getColor(String cell) {
    switch (cell) {
      case "source":
        return Colors.green;
      case "dest":
        return Colors.red;
      case "obs":
        return Colors.black;
      default:
        return Colors.white;
    }
  }

  Color _getCellBackground(int r, int c) {
    for (var robot in robots) {
      if (robot.row == r && robot.col == c) {
        if (robot.id == "R1") return Colors.blue;
        if (robot.id == "R2") return Colors.yellow;
        if (robot.id == "R3") return Colors.orange;
      }
    }
    return getColor(grid[r][c]);
  }

  // ----------------------------
  // Dijkstra with optional blocked keys
  // ----------------------------
  PathResult dijkstraWithDistance(Point start, Point goal, {Set<String>? blockedKeys}) {
    blockedKeys ??= <String>{};
    const inf = 1 << 20;
    final dirs = [Point(1, 0), Point(-1, 0), Point(0, 1), Point(0, -1)];
    List<List<int>> dist = List.generate(rows, (_) => List.generate(cols, (_) => inf));
    List<List<Point?>> prev = List.generate(rows, (_) => List.generate(cols, (_) => null));

    // If start is blocked AND it's not the same as goal, treat unreachable
    if (blockedKeys.contains(_pk(start)) && !_samePoint(start, goal)) {
      return PathResult([], inf);
    }

    dist[start.row][start.col] = 0;
    List<Point> pq = [start];

    while (pq.isNotEmpty) {
      pq.sort((a, b) => dist[a.row][a.col] - dist[b.row][b.col]);
      Point cur = pq.removeAt(0);

      if (cur.row == goal.row && cur.col == goal.col) break;

      for (var d in dirs) {
        int nr = cur.row + d.row;
        int nc = cur.col + d.col;
        if (nr < 0 || nr >= rows || nc < 0 || nc >= cols) continue;
        if (grid[nr][nc] == "obs") continue;
        final key = _pk(Point(nr, nc));
        if (blockedKeys.contains(key)) continue;

        int nd = dist[cur.row][cur.col] + 1;
        if (nd < dist[nr][nc]) {
          dist[nr][nc] = nd;
          prev[nr][nc] = cur;
          pq.add(Point(nr, nc));
        }
      }
    }

    if (dist[goal.row][goal.col] >= inf) {
      return PathResult([], inf);
    }

    List<Point> path = [];
    Point? p = goal;
    while (p != null) {
      path.add(p);
      p = prev[p.row][p.col];
    }
    return PathResult(path.reversed.toList(), dist[goal.row][goal.col]);
  }

  // Attempt to replan from robot current position to its original goal,
  // avoiding reservedCells (set of 'r,c' strings).
  List<Point> tryReplanForRobot(String robotId, Set<String> reservedCells) {
    final robot = robots.firstWhere((r) => r.id == robotId);
    final full = plannedPaths[robotId] ?? [];
    // determine goal: last point of full path (if any)
    if (full.isEmpty) return [];
    final goal = full.last;
    final res = dijkstraWithDistance(Point(robot.row, robot.col), goal, blockedKeys: reservedCells);
    return res.path;
  }

  // ----------------------------
  // Movement helpers
  // ----------------------------
  Future<void> moveRobotAlongPathImmediate(Robot robot, List<Point> path, {int stepMs = 250}) async {
    // used for quick testing single robot movement (not used in mission loop)
    for (var p in path) {
      await Future.delayed(Duration(milliseconds: stepMs));
      if (!mounted) return;
      setState(() {
        robot.row = p.row;
        robot.col = p.col;
      });
    }
  }

  // ----------------------------
  // Assignment helpers
  // ----------------------------
  // Greedy nearest-source assignment (robots -> unique sources)
  Map<String, Point> assignNearestSources() {
    final assigned = <String, Point>{};
    final used = <Point>[];
    for (var robot in robots) {
      Point? best;
      int bestD = 1 << 20;
      for (var s in sources) {
        if (used.any((u) => _samePoint(u, s))) continue;
        final res = dijkstraWithDistance(Point(robot.row, robot.col), s);
        if (res.distance < bestD) {
          bestD = res.distance;
          best = s;
        }
      }
      if (best != null) {
        assigned[robot.id] = best;
        used.add(best);
      }
    }
    return assigned;
  }

  // For each assigned source choose nearest destination (unique)
  Map<String, Point> assignDestinationsForAssignedSources(Map<String, Point> robotToSource) {
    final assigned = <String, Point>{};
    final used = <Point>[];
    for (var robot in robots) {
      final src = robotToSource[robot.id];
      if (src == null) continue;
      Point? best;
      int bestD = 1 << 20;
      for (var d in destinations) {
        if (used.any((u) => _samePoint(u, d))) continue;
        final res = dijkstraWithDistance(src, d);
        if (res.distance < bestD) {
          bestD = res.distance;
          best = d;
        }
      }
      if (best != null) {
        assigned[robot.id] = best;
        used.add(best);
      }
    }
    return assigned;
  }

  // ----------------------------
  // Main mission runner (smarter collision avoidance + replanning)
  // ----------------------------
  Future<void> startMission() async {
    if (missionRunning) return; // do not double start
    if (robots.isEmpty || sources.isEmpty || destinations.isEmpty) return;

    missionRunning = true;
    missionPaused = false;
    plannedPaths.clear();
    robotState.clear();

    // 1) Assignment
    final robotToSource = assignNearestSources();
    final robotToDest = assignDestinationsForAssignedSources(robotToSource);

    // 2) Build initial plannedPaths (robot -> source -> dest)
    for (var robot in robots) {
      final rId = robot.id;
      final start = Point(robot.row, robot.col);
      final src = robotToSource[rId];
      final dst = robotToDest[rId];
      robotState[rId] = (src == null || dst == null) ? 'idle' : 'ready';
      if (src == null || dst == null) {
        plannedPaths[rId] = [];
        continue;
      }
      final p1 = dijkstraWithDistance(start, src).path;
      final p2 = dijkstraWithDistance(src, dst).path;
      final full = <Point>[];
      full.addAll(p1);
      if (p2.isNotEmpty) {
        if (full.isNotEmpty && _samePoint(full.last, p2.first)) {
          full.addAll(p2.sublist(1));
        } else {
          full.addAll(p2);
        }
      }
      plannedPaths[rId] = full;
    }

    // 3) Get horizon
    int maxLen = 0;
    for (var p in plannedPaths.values) {
      if (p.length > maxLen) maxLen = p.length;
    }

    // 4) Tick loop
    for (int tick = 0; tick < maxLen; tick++) {
      currentTick = tick;

      // pause handling
      while (missionPaused) {
        if (!mounted) { missionRunning = false; return; }
        await Future.delayed(const Duration(milliseconds: 100));
      }

      // Build proposed moves and current positions
      final proposed = <String, Point>{};
      final currentPos = <String, Point>{};
      for (var robot in robots) currentPos[robot.id] = Point(robot.row, robot.col);
      for (var robot in robots) {
        final rId = robot.id;
        final path = plannedPaths[rId] ?? [];
        if (tick < path.length) {
          proposed[rId] = path[tick];
        } else {
          proposed[rId] = Point(robot.row, robot.col);
        }
      }

      // RESOLUTION PHASE

      // Start with default resolved == proposed
      final resolved = Map<String, Point>.from(proposed);

      // A) Head-on swap detection & replan for loser (higher lexical id)
      for (var a in robots) {
        for (var b in robots) {
          if (a.id == b.id) continue;
          final pa = proposed[a.id]!;
          final pb = proposed[b.id]!;
          final ca = currentPos[a.id]!;
          final cb = currentPos[b.id]!;
          // swap detected: a->cb and b->ca and they are different (not same cell)
          if (_samePoint(pa, cb) && _samePoint(pb, ca) && !_samePoint(ca, cb)) {
            // loser is lexicographically larger id (R1 < R2 < R3)
            final loserId = a.id.compareTo(b.id) > 0 ? a.id : b.id;
            // prepare reserved set of other robots current & intended positions
            final reserved = <String>{};
            for (var r in robots) {
              if (r.id == loserId) continue;
              reserved.add(_pk(Point(r.row, r.col)));
              reserved.add(_pk(proposed[r.id]!));
            }
            final newPath = tryReplanForRobot(loserId, reserved);
            if (newPath.isNotEmpty) {
              plannedPaths[loserId] = newPath;
              resolved[loserId] = newPath[0];
              robotState[loserId] = 'replanned';
            } else {
              // cannot replan: force wait
              resolved[loserId] = currentPos[loserId]!;
              robotState[loserId] = 'waiting';
            }
          }
        }
      }

      // B) Multi-robot same-target conflicts (>=2 robots want same cell)
      // Build mapping cell->robotList
      final cellMap = <String, List<String>>{};
      for (var e in resolved.entries) {
        final key = _pk(e.value);
        cellMap.putIfAbsent(key, () => []).add(e.key);
      }
      for (var kv in cellMap.entries) {
        final rList = kv.value;
        if (rList.length <= 1) continue;
        rList.sort(); // lexical order: R1 before R2 before R3
        final winner = rList.first;
        for (var i = 1; i < rList.length; i++) {
          final loser = rList[i];
          // reserved avoiding winner and all other current/proposed
          final reserved = <String>{};
          for (var r in robots) {
            if (r.id == loser) continue;
            reserved.add(_pk(Point(r.row, r.col)));
            reserved.add(_pk(resolved[r.id]!));
          }
          final newPath = tryReplanForRobot(loser, reserved);
          if (newPath.isNotEmpty) {
            plannedPaths[loser] = newPath;
            resolved[loser] = newPath[0];
            robotState[loser] = 'replanned';
          } else {
            resolved[loser] = currentPos[loser]!;
            robotState[loser] = 'waiting';
          }
        }
      }

      // Apply resolved moves atomically
      if (!mounted) { missionRunning = false; return; }
      setState(() {
        for (var robot in robots) {
          final newPos = resolved[robot.id]!;
          robot.row = newPos.row;
          robot.col = newPos.col;
          robotState[robot.id] = robotState[robot.id] ?? 'moving';
        }
      });

      // small tick delay
      await Future.delayed(Duration(milliseconds: tickMs));
      if (!mounted) { missionRunning = false; return; }

      // Remove consumed steps from plannedPaths (if robot moved to first planned point)
      for (var robot in robots) {
        final rId = robot.id;
        final path = plannedPaths[rId] ?? [];
        if (path.isNotEmpty) {
          if (_samePoint(path[0], Point(robot.row, robot.col))) {
            plannedPaths[rId] = path.length > 1 ? path.sublist(1) : [];
          }
        }
      }
    } // end tick loop

    // mission finished
    plannedPaths.clear();
    setState(() {
      robotState.updateAll((k, v) => 'done');
      missionRunning = false;
      currentTick = 0;
    });
  }

  // ----------------------------
  // UI actions: spawn, clear, reachsource placeholder
  // ----------------------------
  void clear() {
    setState(() {
      grid = List.generate(rows, (_) => List.generate(cols, (_) => ""));
      sources.clear();
      destinations.clear();
      obstacles.clear();
      robots.clear();
      plannedPaths.clear();
      robotState.clear();
      selectedRobotId = null;
      missionRunning = false;
      missionPaused = false;
    });
  }

  void spawnRobotsSafe() {
    // find empty cells and spawn first three
    final empties = <Point>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (grid[r][c] == "" &&
            !sources.any((p) => _samePoint(p, Point(r, c))) &&
            !destinations.any((p) => _samePoint(p, Point(r, c))) &&
            !obstacles.any((p) => _samePoint(p, Point(r, c)))) {
          empties.add(Point(r, c));
        }
      }
    }
    setState(() {
      if (empties.length >= 3) {
        robots = [
          Robot(id: "R1", row: empties[0].row, col: empties[0].col),
          Robot(id: "R2", row: empties[1].row, col: empties[1].col),
          Robot(id: "R3", row: empties[2].row, col: empties[2].col),
        ];
      } else {
        // fallback positions
        robots = [Robot(id: "R1", row: 0, col: 0), Robot(id: "R2", row: 0, col: 1), Robot(id: "R3", row: 0, col: 2)];
      }
      // reset planning state
      plannedPaths.clear();
      robotState.clear();
    });
  }

  // ----------------------------
  // Build UI
  // ----------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(80),
        child: AppBar(
          elevation: 0,
          backgroundColor: Colors.transparent,
          centerTitle: false,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF141E30),
                  Color(0xFF243B55),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: const [
              Text(
                'Warehouse Command Center',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: Colors.grey
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Multi-Robot Path Planning System',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white70,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ),


      body: Column(
        children: [
          // grid display
          Expanded(
            child: GridView.builder(
              itemCount: rows * cols,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols),
              itemBuilder: (context, index) {
                final r = index ~/ cols;
                final c = index % cols;
                return GestureDetector(
                  onTap: () {
                    // robot selection priority
                    for (var robot in robots) {
                      if (robot.row == r && robot.col == c) {
                        setState(() => selectedRobotId = robot.id);
                        return;
                      }
                    }
                    // prevent placing on robot
                    for (var robot in robots) {
                      if (robot.row == r && robot.col == c) return;
                    }
                    setState(() {
                      if (grid[r][c] == "") {
                        grid[r][c] = "source";
                        if (!sources.any((p) => _samePoint(p, Point(r, c)))) sources.add(Point(r, c));
                      } else if (grid[r][c] == "source") {
                        grid[r][c] = "";
                        sources.removeWhere((p) => _samePoint(p, Point(r, c)));
                      }
                      // clear planned paths & states (UI)
                      plannedPaths.clear();
                      robotState.clear();
                    });
                  },
                  onDoubleTap: () {
                    for (var robot in robots) {
                      if (robot.row == r && robot.col == c) return;
                    }
                    setState(() {
                      if (grid[r][c] == "") {
                        grid[r][c] = "dest";
                        if (!destinations.any((p) => _samePoint(p, Point(r, c)))) destinations.add(Point(r, c));
                      } else if (grid[r][c] == "dest") {
                        grid[r][c] = "";
                        destinations.removeWhere((p) => _samePoint(p, Point(r, c)));
                      }
                      plannedPaths.clear();
                      robotState.clear();
                    });
                  },
                  onLongPress: () {
                    // prevent placing obstacle on robot
                    for (var robot in robots) {
                      if (robot.row == r && robot.col == c) return;
                    }
                    setState(() {
                      if (grid[r][c] == "source") sources.removeWhere((p) => _samePoint(p, Point(r, c)));
                      if (grid[r][c] == "dest") destinations.removeWhere((p) => _samePoint(p, Point(r, c)));
                      if (grid[r][c] == "obs") {
                        grid[r][c] = "";
                        obstacles.removeWhere((p) => _samePoint(p, Point(r, c)));
                      } else if (grid[r][c] == "") {
                        grid[r][c] = "obs";
                        if (!obstacles.any((p) => _samePoint(p, Point(r, c)))) obstacles.add(Point(r, c));
                      }
                      plannedPaths.clear();
                      robotState.clear();
                    });
                  },
                  child: Container(
                    margin: const EdgeInsets.all(1),
                    color: _getCellBackground(r, c),
                    child: _buildCellContent(r, c),
                  ),
                );
              },
            ),
          ),

          // info row (selected robot & tick)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(selectedRobotId == null ? 'No robot selected' : 'Selected: $selectedRobotId'),
                Text('Tick: $currentTick'),
              ],
            ),
          ),
        ],
      ),

      // bottom controls + legend
      bottomNavigationBar: Container(
        color: Colors.grey.shade200,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [

            // --- Row 1: Main Controls ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton(
                  onPressed: clear,
                  child: const Text("Clear"),
                ),
                ElevatedButton(
                  onPressed: spawnRobotsSafe,
                  child: const Text("Spawn Robots"),
                ),
                ElevatedButton(
                  onPressed: missionRunning ? () {
                    setState(() => missionPaused = !missionPaused);
                  } : startMission,
                  child: Text(
                    missionRunning
                        ? (missionPaused ? "Resume" : "Pause")
                        : "Start",
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // --- Row 2: Speed Slider ---
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text("Speed: "),
                SizedBox(
                  width: 200,
                  child: Slider(
                    value: tickMs.toDouble(),
                    min: 100,
                    max: 800,
                    divisions: 7,
                    label: "${tickMs} ms",
                    onChanged: (v) {
                      setState(() {
                        tickMs = v.toInt();
                      });
                    },
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // --- Row 3: Legend ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _legendTile(Colors.blue, 'R1'),
                _legendTile(Colors.yellow, 'R2'),
                _legendTile(Colors.orange, 'R3'),
                _legendTile(Colors.green, 'SRC'),
                _legendTile(Colors.red, 'DST'),
                _legendTile(Colors.black, 'OBS'),
              ],
            ),
          ],
        ),
      ),

    );
  }

  Widget _legendTile(Color color, String label) {
    return Row(
      children: [
        Container(width: 18, height: 18, color: color),
        const SizedBox(width: 6),
        Text(label),
      ],
    );
  }

  Widget _buildCellContent(int r, int c) {
    // robot label
    for (var robot in robots) {
      if (robot.row == r && robot.col == c) {
        final textColor = robot.id == "R2" ? Colors.black : Colors.white;
        final isSelected = selectedRobotId == robot.id;
        return Center(
          child: Text(
            robot.id,
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: isSelected ? 16 : 14),
          ),
        );
      }
    }

    // planned path dot
    bool inPlanned = plannedPaths.values.any((path) => path.any((p) => p.row == r && p.col == c));
    if (inPlanned) {
      return const Center(child: Icon(Icons.fiber_manual_record, size: 8, color: Colors.black26));
    }

    return const SizedBox.shrink();
  }
}
