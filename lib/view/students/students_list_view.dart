import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../model/student_model.dart';
import '../../utils/date_formatter.dart';
import 'add_student_view.dart';

class StudentsListView extends StatefulWidget {
  const StudentsListView({super.key});

  @override
  State<StudentsListView> createState() => _StudentsListViewState();
}

class _StudentsListViewState extends State<StudentsListView> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Students')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const AddStudentView())),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add Student'),
      ),
      body: StreamBuilder(
        stream: FirebaseFirestore.instance
            .collection('students')
            .orderBy('createdAt', descending: false)
            .snapshots(),
        builder: (context, snapshot) {
          log("===>> Pixel 10a :: data:; ${snapshot.data?.docs.length}");
          if (snapshot.data!.docs.isEmpty) {
            return _Message(
              icon: Icons.groups_outlined,
              text: 'No students yet.\nTap "Add Student" to create one.',
            );
          } else {
            final realtimeData = [];
            for (var element in snapshot.data!.docs) {
              final item = StudentModel.fromDoc(element);
              realtimeData.add(item);
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: realtimeData.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) =>
                  _StudentCard(student: realtimeData.elementAt(index)),
            );
          }
          return SizedBox();
        },
      ),
      // isLoading
      //     ? Center(child: CircularProgressIndicator())
      //     : studentsData.isEmpty
      //     ? _Message(
      //         icon: Icons.groups_outlined,
      //         text: 'No students yet.\nTap "Add Student" to create one.',
      //       )
      //     : ListView.separated(
      //         padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      //         itemCount: studentsData.length,
      //         separatorBuilder: (_, _) => const SizedBox(height: 12),
      //         itemBuilder: (_, index) =>
      //             _StudentCard(student: studentsData.elementAt(index)),
      //       ),
    );
  }
}

class _StudentCard extends StatelessWidget {
  const _StudentCard({required this.student});

  final StudentModel student;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final initial = student.name.isEmpty
        ? '?'
        : student.name.characters.first.toUpperCase();

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Roll #${student.rollNo} · ${student.course}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            _InfoRow(icon: Icons.email_outlined, text: student.email),
            _InfoRow(icon: Icons.phone_outlined, text: student.phone),
            _InfoRow(
              icon: Icons.cake_outlined,
              text: 'DOB: ${DateFormatter.date(student.dateOfBirth)}',
            ),
            _InfoRow(
              icon: Icons.access_time,
              text: 'Added: ${DateFormatter.dateTime(student.createdAt)}',
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 16, color: theme.colorScheme.outline),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
