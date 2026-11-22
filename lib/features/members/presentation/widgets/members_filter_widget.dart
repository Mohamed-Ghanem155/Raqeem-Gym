import 'package:flutter/material.dart';

class MembersFilterWidget extends StatefulWidget {
  final Function(String) onSearch;
  final Function(String) onFilterChanged;

  const MembersFilterWidget({
    super.key,
    required this.onSearch,
    required this.onFilterChanged,
  });

  @override
  State<MembersFilterWidget> createState() => _MembersFilterWidgetState();
}

class _MembersFilterWidgetState extends State<MembersFilterWidget> {
  String _selected = 'الكل';

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            onChanged: widget.onSearch,
            decoration: InputDecoration(
              hintText: 'ابحث عن اسم أو كود...',
              prefixIcon: const Icon(Icons.search),
              fillColor: Colors.white,
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selected,
              items: ['الكل', 'نشط', 'مجمد', 'منتهي'].map((String value) {
                return DropdownMenuItem<String>(
                  value: value,
                  child: Text(value),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => _selected = val);
                  widget.onFilterChanged(val);
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}
