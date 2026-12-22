import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class SubjectManagementPage extends StatefulWidget {
  final String schoolId;

  const SubjectManagementPage({super.key, required this.schoolId});

  @override
  State<SubjectManagementPage> createState() => _SubjectManagementPageState();
}

class _SubjectManagementPageState extends State<SubjectManagementPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _departmentController = TextEditingController();
  bool _saving = false;

  CollectionReference<Map<String, dynamic>> get _subjects => FirebaseFirestore
      .instance.collection('schools').doc(widget.schoolId).collection('subjects');
  CollectionReference<Map<String, dynamic>> get _departments => FirebaseFirestore
      .instance.collection('schools').doc(widget.schoolId).collection('departments');
  CollectionReference<Map<String, dynamic>> get _teachers => FirebaseFirestore
      .instance.collection('schools').doc(widget.schoolId).collection('teachers');

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _subjectController.dispose();
    _departmentController.dispose();
    super.dispose();
  }

  String _docId(String value) => value.trim().toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');

  Future<void> _addMasterItem({required bool isSubject}) async {
    final controller = isSubject ? _subjectController : _departmentController;
    final name = controller.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) return;
    setState(() => _saving = true);
    try {
      final collection = isSubject ? _subjects : _departments;
      final id = _docId(name);
      if (id.isEmpty) return;
      await collection.doc(id).set({
        'name': name,
        'nameLower': name.toLowerCase(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      controller.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${isSubject ? 'Subject' : 'Department'} saved successfully')),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to save: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editItem({required bool isSubject, required String id, required String oldName}) async {
    final controller = TextEditingController(text: oldName);
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Edit ${isSubject ? 'Subject' : 'Studied Department'}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (newName == null || newName.trim().isEmpty || newName.trim() == oldName) return;
    final cleanName = newName.trim().replaceAll(RegExp(r'\s+'), ' ');
    final collection = isSubject ? _subjects : _departments;
    final newId = _docId(cleanName);
    if (newId.isEmpty) return;
    setState(() => _saving = true);
    try {
      if (isSubject) {
        final teacherSnapshot = await _teachers.get();
        final batch = FirebaseFirestore.instance.batch();
        for (final teacher in teacherSnapshot.docs) {
          final data = teacher.data();
          final oldSubjects = (data['subjects'] as List? ?? []).map((e) => e.toString()).toList();
          if (oldSubjects.contains(oldName)) {
            final updated = oldSubjects.map((s) => s == oldName ? cleanName : s).toSet().toList();
            batch.update(teacher.reference, {'subjects': updated, 'updatedAt': FieldValue.serverTimestamp()});
          }
        }
        batch.set(collection.doc(newId), {
          'name': cleanName, 'nameLower': cleanName.toLowerCase(), 'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        if (newId != id) batch.delete(collection.doc(id));
        await batch.commit();
      } else {
        final teacherSnapshot = await _teachers.get();
        final batch = FirebaseFirestore.instance.batch();
        for (final teacher in teacherSnapshot.docs) {
          final data = teacher.data();
          final department = (data['studiedDepartment'] ?? data['department'] ?? '').toString();
          if (department == oldName) {
            batch.update(teacher.reference, {
              'department': cleanName,
              'studiedDepartment': cleanName,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }
        }
        batch.set(collection.doc(newId), {
          'name': cleanName, 'nameLower': cleanName.toLowerCase(), 'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        if (newId != id) batch.delete(collection.doc(id));
        await batch.commit();
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Updated successfully')),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to update: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteItem({required bool isSubject, required String id, required String name}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm deletion'),
        content: Text(isSubject
            ? 'Delete "$name" and remove it from all teachers who currently have it assigned?'
            : 'Delete "$name" and clear it from teachers who currently have it selected?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton.tonal(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _saving = true);
    try {
      final teacherSnapshot = await _teachers.get();
      final batch = FirebaseFirestore.instance.batch();
      for (final teacher in teacherSnapshot.docs) {
        final data = teacher.data();
        if (isSubject) {
          final oldSubjects = (data['subjects'] as List? ?? []).map((e) => e.toString()).toList();
          if (oldSubjects.contains(name)) {
            batch.update(teacher.reference, {
              'subjects': oldSubjects.where((s) => s != name).toList(),
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }
        } else {
          final department = (data['studiedDepartment'] ?? data['department'] ?? '').toString();
          if (department == name) {
            batch.update(teacher.reference, {
              'department': FieldValue.delete(),
              'studiedDepartment': FieldValue.delete(),
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }
        }
      }
      batch.delete((isSubject ? _subjects : _departments).doc(id));
      await batch.commit();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Deleted and teacher records synchronised')),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to delete: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildMasterTab({required bool isSubject}) {
    final controller = isSubject ? _subjectController : _departmentController;
    final stream = (isSubject ? _subjects : _departments).orderBy('name').snapshots();
    final title = isSubject ? 'Subject' : 'Studied Department';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Enter $title name',
                    hintText: isSubject ? 'e.g. Mathematics' : 'e.g. Computer Science',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onSubmitted: (_) => _addMasterItem(isSubject: isSubject),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: _saving ? null : () => _addMasterItem(isSubject: isSubject),
                child: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: stream,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) return const Center(child: Text('Unable to load data.'));
              final docs = snapshot.data?.docs ?? [];
              if (docs.isEmpty) {
                return Center(
                  child: Text('No ${isSubject ? 'subjects' : 'studied departments'} created yet.'),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                itemCount: docs.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final doc = docs[index];
                  final name = (doc.data()['name'] ?? '').toString();
                  return Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: isSubject ? Colors.deepPurple.shade50 : Colors.teal.shade50,
                        child: Icon(isSubject ? Icons.menu_book : Icons.account_tree_outlined,
                            color: isSubject ? Colors.deepPurple : Colors.teal),
                      ),
                      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      trailing: Wrap(
                        spacing: 0,
                        children: [
                          IconButton(
                            tooltip: 'Edit', icon: const Icon(Icons.edit_outlined),
                            onPressed: _saving ? null : () => _editItem(isSubject: isSubject, id: doc.id, oldName: name),
                          ),
                          IconButton(
                            tooltip: 'Delete', icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: _saving ? null : () => _deleteItem(isSubject: isSubject, id: doc.id, name: name),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: const Text('Subject & Department Management', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [Tab(text: 'Subjects', icon: Icon(Icons.menu_book)), Tab(text: 'Studied Departments', icon: Icon(Icons.account_tree_outlined))],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildMasterTab(isSubject: true), _buildMasterTab(isSubject: false)],
      ),
    );
  }
}

