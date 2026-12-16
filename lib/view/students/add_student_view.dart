import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../model/student_model.dart';
import '../../utils/date_formatter.dart';
import '../../utils/validators.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/primary_button.dart';
import '../widgets/snackbar.dart';

class AddStudentView extends StatefulWidget {
  const AddStudentView({super.key});

  @override
  State<AddStudentView> createState() => _AddStudentViewState();
}

class _AddStudentViewState extends State<AddStudentView> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _rollCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _courseCtrl = TextEditingController();
  DateTime? _dateOfBirth;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _rollCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _courseCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(now.year - 18),
      firstDate: DateTime(1850),
      lastDate: now,
    );
    if (picked != null) setState(() => _dateOfBirth = picked);
  }

  String? _required(String? v, String field) =>
      (v == null || v.trim().isEmpty) ? '$field is required' : null;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final student = StudentModel(
      id: '',
      // Firestore will generate the id.
      name: _nameCtrl.text.trim(),
      rollNo: _rollCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      course: _courseCtrl.text.trim(),
      dateOfBirth: _dateOfBirth,
    );
    log("StudentData:: == > ${student.toCreateMap()}");

    setState(() => _isSaving = true);
    try {
      await FirebaseFirestore.instance
          .collection('students')
          .add(student.toCreateMap());
      if (!mounted) return;
      showAppSnackBar(context, 'Student added');
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, 'Failed to add student', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Add Student')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              AuthTextField(
                controller: _nameCtrl,
                label: 'Full name',
                icon: Icons.person_outline,
                validator: Validators.name,
              ),
              const SizedBox(height: 16),
              AuthTextField(
                controller: _rollCtrl,
                label: 'Roll number',
                icon: Icons.badge_outlined,
                validator: (v) => _required(v, 'Roll number'),
              ),
              const SizedBox(height: 16),
              AuthTextField(
                controller: _emailCtrl,
                label: 'Email',
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                validator: Validators.email,
              ),
              const SizedBox(height: 16),
              AuthTextField(
                controller: _phoneCtrl,
                label: 'Phone',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                validator: (v) => _required(v, 'Phone'),
              ),
              const SizedBox(height: 16),
              AuthTextField(
                controller: _courseCtrl,
                label: 'Course / Class',
                icon: Icons.school_outlined,
                textInputAction: TextInputAction.done,
                validator: (v) => _required(v, 'Course'),
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: _pickDateOfBirth,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Date of birth',
                    prefixIcon: const Icon(Icons.cake_outlined),
                    suffixIcon: const Icon(Icons.calendar_month),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _dateOfBirth == null
                        ? 'Select date'
                        : DateFormatter.date(_dateOfBirth),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 16,
                    color: theme.colorScheme.outline,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Created / updated time is set by the Firebase server.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              PrimaryButton(
                label: 'Save Student',
                isLoading: _isSaving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
