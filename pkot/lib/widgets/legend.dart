import 'package:flutter/material.dart';

class LegendWidget extends StatelessWidget {
  const LegendWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text('Legend', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height:6),
            _Row(color: Color(0xFF00C853), label: 'Best route'),
            _Row(color: Color(0xFFFF9100), label: 'Alternative'),
            _Row(color: Color(0xFF2166F3), label: 'Flood report'),
            SizedBox(height:6),
            Text('Tap map to set Start & End. Slider adjusts safety weight β.')
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final Color color; final String label;
  const _Row({required this.color, required this.label});
  @override
  Widget build(BuildContext context){
    return Row(children:[
      Container(width:18,height:6,color: color), const SizedBox(width:8), Text(label)
    ]);
  }
}