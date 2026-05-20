import 'package:flutter/material.dart';
import 'package:viora/screens/Chat_Screen.dart';


class QandAScreen extends StatelessWidget {
  final String? documentName;

  const QandAScreen({super.key, this.documentName});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: documentName == null
              ? null
              : () {
                  print('NAVIGATION -> intent: document_qa document: $documentName');
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(
                        intent: 'document_qa',
                        documentName: documentName!,
                      ),
                    ),
                  );
                },
          child: const Text('Open Q&A Chat'),
        ),
      ),
    );
  }

}