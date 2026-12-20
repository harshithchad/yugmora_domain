import 'package:flutter/material.dart';
import 'client.dart';
import 'commute_app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeClient();
  runApp(const CommuteApp());
}