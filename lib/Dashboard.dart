import 'package:flutter/material.dart';
import 'Grid.dart';
import 'ML.dart';

class Dashboard extends StatelessWidget {
  const Dashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1117),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              /// 🔥 TITLE
              const Text(
                'Command Dashboard',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Autonomous Warehouse Intelligence System',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white70,
                ),
              ),

              const SizedBox(height: 30),

              /// 🚀 QUICK ACTIONS GRID
              Expanded(
                child: GridView.count(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 1.05,
                  children: [

                    _ActionCard(
                      icon: Icons.warehouse_rounded,
                      title: 'Warehouse Grid',
                      subtitle: 'Robot navigation & planning',
                      gradient: const [
                        Color(0xFF11998E),
                        Color(0xFF38EF7D),
                      ],
                      onTap: () {
                        // Bottom nav index = 1
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => WarehouseApp()),
                        );
                      },
                    ),

                    _ActionCard(
                      icon: Icons.psychology_alt_rounded,
                      title: 'ML Prediction',
                      subtitle: 'Stock demand forecasting',
                      gradient: const [
                        Color(0xFF4776E6),
                        Color(0xFF8E54E9),
                      ],
                      onTap: () {
                        Navigator.push(context,
                        MaterialPageRoute(builder: (context) => Prediction())
                        );
                      }

                    ),

                    _ActionCard(
                      icon: Icons.timeline_rounded,
                      title: 'Simulation',
                      subtitle: 'Multi-robot execution',
                      gradient: const [
                        Color(0xFFee0979),
                        Color(0xFFff6a00),
                      ],
                      onTap: () {},
                    ),

                    _ActionCard(
                      icon: Icons.insights_rounded,
                      title: 'System Overview',
                      subtitle: 'Architecture & flow',
                      gradient: const [
                        Color(0xFF141E30),
                        Color(0xFF243B55),
                      ],
                      onTap: () {
                        // Bottom nav index = 3

                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              /// 🎯 FOOTER STATEMENT
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white10),
                ),
                child: const Text(
                  'Designed for real-time warehouse automation using '
                      'multi-agent path planning and machine learning.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 🔹 QUICK ACTION CARD
class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> gradient;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: gradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.4),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Colors.white, size: 36),
              const Spacer(),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
