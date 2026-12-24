import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:fbi_intel/app.dart';
import 'package:fbi_intel/data/offline/fbi_repository.dart';
import 'package:fbi_intel/data/offline/local_database.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/screens/core/splash_screen.dart';
import 'package:fbi_intel/core/result.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  runApp(
    const _FbiRoot(),
  );
}

class _FbiRoot extends StatefulWidget {
  const _FbiRoot();

  @override
  State<_FbiRoot> createState() => _FbiRootState();
}

class _FbiRootState extends State<_FbiRoot> {
  bool _showSplash = true;
  String _engineStatus = 'DATA UNAVAILABLE';

  @override
  void initState() {
    super.initState();
    _initEngine();
  }

  Future<void> _initEngine() async {
    // Opens fbi_local.db and seeds relation/governance tables. Falls back to
    // the in-memory repositories silently if storage is unavailable.
    await LocalDatabase.init();

    // The shard path is explicit configuration — never guessed. See README.
    final path = await FbiRepository.shardPath();
    if (path == null) {
      _engineStatus =
          'DATA UNAVAILABLE — set ssd_path in filesDir/fbi_config.json';
    } else {
      final result = await FbiRepository.configure(path);
      if (result is RepoSuccess<String>) {
        _engineStatus = 'ENGINE READY — SQLite shards connected';
      } else if (result is RepoFailure<String>) {
        _engineStatus = 'DATA UNAVAILABLE — ${result.message}';
      } else {
        _engineStatus = 'DATA UNAVAILABLE';
      }
    }

    if (!mounted) return;
    setState(() => _showSplash = false);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FBI Field Intelligence',
      home: _showSplash
          ? const SplashScreen()
          : FbiApp(engineStatus: _engineStatus),
      routes: {
        '/lock': (_) => FbiApp(engineStatus: _engineStatus),
      },
    );
  }
}
