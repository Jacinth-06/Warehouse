import 'package:flutter/material.dart';
import 'api_service.dart';

class Prediction extends StatefulWidget {
  const Prediction({super.key});

  @override
  State<Prediction> createState() => _PredictionState();
}

class _PredictionState extends State<Prediction> {
  List<double>? predictions;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _loadPredictions();
  }

  Future<void> _loadPredictions() async {
    try {
      final result = await fetchPredictions();
      setState(() {
        predictions = result;
        loading = false;
      });
    } catch (_) {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        backgroundColor: Color(0xFF0E1117),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (predictions == null || predictions!.isEmpty) {
      return const Scaffold(
        backgroundColor: Color(0xFF0E1117),
        body: Center(child: Text("No prediction data available")),
      );
    }

    final latest = predictions!.last;
    final previous =
    predictions!.length > 1 ? predictions![predictions!.length - 2] : null;

    final deltaPercent = previous != null
        ? ((latest - previous) / previous) * 100
        : 0.0;

    return Scaffold(
      backgroundColor: const Color(0xFF0E1117),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(80),
        child: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF141E30), Color(0xFF243B55)],
              ),
            ),
          ),
          title: const Text(
            "Sales Forecast Output",
            style: TextStyle(
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// 🔮 Latest Forecast
            _glassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Latest Forecasted Value",
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "₹ ${latest.toStringAsFixed(2)}",
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.greenAccent,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        deltaPercent >= 0
                            ? Icons.arrow_upward
                            : Icons.arrow_downward,
                        color: deltaPercent >= 0
                            ? Colors.greenAccent
                            : Colors.redAccent,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        "${deltaPercent.toStringAsFixed(2)}% change from previous forecast",
                        style: TextStyle(
                          color: deltaPercent >= 0
                              ? Colors.greenAccent
                              : Colors.redAccent,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            /// 📊 Forecast Timeline
            const Text(
              "Forecast Timeline",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 12),

            Expanded(
              child: ListView.builder(
                itemCount: predictions!.length,
                itemBuilder: (context, index) {
                  return _glassCard(
                    child: Row(
                      children: [
                        const Icon(Icons.show_chart,
                            color: Colors.cyanAccent),
                        const SizedBox(width: 12),
                        Text(
                          "Forecast ${index + 1}:  ₹ ${predictions![index].toStringAsFixed(2)}",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            /// ✅ System status (truthful)
            const SizedBox(height: 12),
            const Text(
              "Status: Prediction generated from trained ML model",
              style: TextStyle(
                color: Colors.white38,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glassCard({required Widget child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white10),
      ),
      child: child,
    );
  }
}
