import 'package:flutter/material.dart';
import 'package:ghclient/common/widgets/expressive_loading_indicator.dart';

class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ExpressiveLoadingIndicator(size: 56, contained: true),
            SizedBox(height: 15.0),
            Text('登录中…'),
          ],
        ),
      ),
    );
  }
}
