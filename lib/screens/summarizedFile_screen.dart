import 'package:flutter/material.dart';
import 'package:viora/screens/Chat_Screen.dart';

class SummarizedFileScreen extends StatelessWidget {
  final String? documentName;

  const SummarizedFileScreen({super.key, this.documentName});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: documentName == null
              ? null
              : () {
                  print('NAVIGATION -> intent: summarize_content document: $documentName');
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(
                        intent: 'summarize_content',
                        documentName: documentName!,
                      ),
                    ),
                  );
                },
          child: const Text('Open Summary Chat'),
        ),
      ),
    );
  }

}