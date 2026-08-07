import 'package:flutter/material.dart';

import '../core/theme.dart';

/// 尚未實作的分頁先導到這個佔位畫面，等對應功能的 Step 做完再換成真正的畫面。
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: ClaudeColors.mutedIcon),
            const SizedBox(height: 16),
            Text(
              '$title即將推出',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text('這個功能還在開發中，敬請期待。'),
          ],
        ),
      ),
    );
  }
}
