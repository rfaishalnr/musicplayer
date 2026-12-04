import 'package:flutter/material.dart';

import '../core/audio_handler.dart';
import '../core/theme.dart';

const _presets = <String, List<double>>{
  'Datar': [0, 0, 0, 0, 0],
  'Bass': [6, 4, 1, 0, 0],
  'Vokal': [-2, 0, 3, 3, 1],
  'Rock': [4, 2, -1, 2, 4],
  'Pop': [-1, 2, 4, 2, -1],
};

class EqualizerScreen extends StatefulWidget {
  const EqualizerScreen({super.key});

  @override
  State<EqualizerScreen> createState() => _EqualizerScreenState();
}

class _EqualizerScreenState extends State<EqualizerScreen> {
  bool _enabled = true;
  double _bass = 0;
  double _loudness = 0;
  double _minDb = -15;
  double _maxDb = 15;
  List<double> _gains = [];
  List<double> _centers = [];

  @override
  void initState() {
    super.initState();
    audioHandler.setEqEnabled(_enabled);
    _load();
  }

  // Nilai band baru tersedia setelah ada lagu yang dimuat.
  Future<void> _load() async {
    try {
      final p = await audioHandler.equalizer.parameters;
      if (!mounted) return;
      setState(() {
        _minDb = p.minDecibels;
        _maxDb = p.maxDecibels;
        _gains = p.bands.map((b) => b.gain).toList();
        _centers = p.bands.map((b) => b.centerFrequency).toList();
      });
    } catch (_) {}
  }

  Future<void> _setBand(int i, double db) async {
    setState(() => _gains[i] = db);
    final p = await audioHandler.equalizer.parameters;
    await p.bands[i].setGain(db);
  }

  Future<void> _applyPreset(List<double> values) async {
    await audioHandler.applyPreset(values);
    await _load();
  }

  String _hz(double hz) => hz >= 1000
      ? '${(hz / 1000).toStringAsFixed(hz % 1000 == 0 ? 0 : 1)}k'
      : '${hz.round()}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Kembali',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Equalizer'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Aktifkan equalizer'),
            value: _enabled,
            activeColor: kAccent,
            onChanged: (v) {
              setState(() => _enabled = v);
              audioHandler.setEqEnabled(v);
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in _presets.entries)
                ActionChip(
                  backgroundColor: kSurfaceHigh,
                  side: const BorderSide(color: Colors.white12),
                  label: Text(e.key),
                  onPressed: _enabled ? () => _applyPreset(e.value) : null,
                ),
            ],
          ),
          const SizedBox(height: 24),
          if (_gains.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text(
                    'Putar lagu dulu untuk mengatur equalizer.',
                    style: TextStyle(color: kMuted),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            SizedBox(
              height: 260,
              child: Row(
                children: [
                  for (var i = 0; i < _gains.length; i++)
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(
                            child: RotatedBox(
                              quarterTurns: 3,
                              child: Slider(
                                min: _minDb,
                                max: _maxDb,
                                value:
                                    _gains[i].clamp(_minDb, _maxDb).toDouble(),
                                activeColor: kAccent,
                                onChanged:
                                    _enabled ? (v) => _setBand(i, v) : null,
                              ),
                            ),
                          ),
                          Text(
                            _hz(_centers[i]),
                            style: const TextStyle(fontSize: 11, color: kMuted),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 24),
          const Text('Bass boost'),
          Slider(
            value: _bass,
            activeColor: kAccent,
            onChanged: _enabled
                ? (v) {
                    setState(() => _bass = v);
                    audioHandler.setBassBoost(v);
                  }
                : null,
            onChangeEnd: (_) => _load(),
          ),
          const SizedBox(height: 8),
          const Text('Penguat volume (dB)'),
          Slider(
            min: 0,
            max: 10,
            value: _loudness,
            activeColor: kAccent,
            onChanged: _enabled
                ? (v) {
                    setState(() => _loudness = v);
                    audioHandler.setLoudness(v);
                  }
                : null,
          ),
          const SizedBox(height: 8),
          const Text(
            'Bass boost mengatur dua pita terendah, jadi nilai pita tersebut ikut berubah.',
            style: TextStyle(color: kMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}