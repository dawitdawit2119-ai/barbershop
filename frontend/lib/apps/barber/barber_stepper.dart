import 'package:flutter/material.dart';
import '../../core/widgets/motion.dart';

/// Visual progress: Booked → Arrived → Cutting → Done
class BarberStepper extends StatelessWidget {
  final String status;

  const BarberStepper({super.key, required this.status});

  int get _currentIndex {
    switch (status) {
      case 'BOOKED':
      case 'PENDING_PAYMENT':
        return 0;
      case 'ARRIVED':
        return 1;
      case 'IN_SERVICE':
        return 2;
      case 'COMPLETED':
        return 3;
      default:
        return 0;
    }
  }

  static const _labels = ['Booked', 'Arrived', 'Cutting', 'Done'];

  @override
  Widget build(BuildContext context) {
    final current = _currentIndex;
    final progress = current >= 3 ? 1.0 : current / (_labels.length - 1);
    final reduceMotion = prefersReducedMotion(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 24),
                decoration: BoxDecoration(
                  color: Colors.white12,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
                duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                builder: (context, animatedProgress, child) => FractionallySizedBox(
                  widthFactor: animatedProgress,
                  child: child,
                ),
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  decoration: BoxDecoration(
                    color: Colors.amber,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: List.generate(_labels.length, (i) {
              final done = i < current;
              final active = i == current;
              return Expanded(
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done ? Colors.amber : Colors.transparent,
                        border: Border.all(
                          color: active || done ? Colors.amber : Colors.white24,
                          width: 2,
                        ),
                        boxShadow: active
                            ? [BoxShadow(color: Colors.amber.withValues(alpha: 0.35), blurRadius: 8)]
                            : null,
                      ),
                      child: Center(
                        child: KCrossFade(
                          value: done,
                          child: done
                              ? const Icon(Icons.check, size: 14, color: Colors.black, key: ValueKey('done'))
                              : Text(
                                  '${i + 1}',
                                  key: const ValueKey('num'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: active ? Colors.amber : Colors.white38,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _labels[i],
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: active ? FontWeight.w600 : FontWeight.normal,
                        color: active || done ? Colors.white70 : Colors.white38,
                        letterSpacing: 0.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

String barberGreeting() {
  final h = DateTime.now().hour;
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  return 'Good evening';
}
