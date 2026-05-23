import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';

class SettingsScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  final VoidCallback onProfileUpdated;

  const SettingsScreen({
    Key? key,
    required this.userData,
    required this.onProfileUpdated,
  }) : super(key: key);

  @override
  _SettingsScreenState createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _salaryController;
  Uint8List? _newImageBytes;
  String? _newImageName;
  bool _isLoading = false;
  final ApiService _apiService = ApiService();
  late String _baseUrl;

  @override
  void initState() {
    super.initState();
    _baseUrl =
        dotenv.env['API_BASE_URL'] ??
        dotenv.env['API_URL'] ??
        'http://localhost:4000';
    _nameController = TextEditingController(
      text: widget.userData['username'] ?? '',
    );
    _salaryController = TextEditingController(
      text: widget.userData['salary']?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _salaryController.dispose();
    super.dispose();
  }

  String? _getFullImageUrl() {
    final picturePath = widget.userData['profilePicture'];
    if (picturePath == null || picturePath.toString().isEmpty) return null;
    String cleanPath = picturePath.toString();
    if (cleanPath.startsWith('/')) cleanPath = cleanPath.substring(1);
    return '$_baseUrl/$cleanPath';
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      setState(() {
        _newImageBytes = bytes;
        _newImageName = picked.name;
      });
    }
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    final newName = _nameController.text.trim();
    final newSalary = double.tryParse(_salaryController.text.trim());
    if (newSalary == null) {
      _showSnackBar('Invalid salary amount', Colors.red);
      setState(() => _isLoading = false);
      return;
    }
    bool success = false;
    String message = '';
    if (_newImageBytes != null && _newImageName != null) {
      final imageResult = await _apiService.updateProfileImage(
        _newImageBytes!,
        _newImageName!,
      );
      if (imageResult['success']) {
        success = true;
        message = imageResult['message'];
      } else {
        message = imageResult['message'];
        setState(() => _isLoading = false);
        _showSnackBar(message, Colors.red);
        return;
      }
    }
    final profileResult = await _apiService.updateProfile(
      name: newName,
      salary: newSalary,
    );
    if (profileResult['success']) {
      success = true;
      message = profileResult['message'];
    } else {
      message = profileResult['message'];
    }
    setState(() => _isLoading = false);
    if (success) {
      _showSnackBar(message, Colors.green);
      widget.onProfileUpdated();
      Navigator.pop(context);
    } else {
      _showSnackBar(message, Colors.red);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Delete Account',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Are you sure? This will permanently delete your account and all your data. This action cannot be undone.',
          style: TextStyle(color: Colors.white70),
        ),
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Color(0xFF94A3B8)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Color(0xFFEF4444)),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) await _deleteAccount();
  }

  Future<void> _deleteAccount() async {
    setState(() => _isLoading = true);
    final result = await _apiService.deleteAccount();
    setState(() => _isLoading = false);
    if (result['success']) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account deleted. Logging out...'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
    } else {
      _showSnackBar(result['message'], Colors.red);
    }
  }

  void _showSnackBar(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentImageUrl = _getFullImageUrl();
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E17),
      appBar: AppBar(
        title: const Text('Settings', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Center(
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 60,
                      backgroundColor: const Color(0xFF1E293B),
                      backgroundImage: _newImageBytes != null
                          ? MemoryImage(_newImageBytes!)
                          : (currentImageUrl != null
                                ? NetworkImage(currentImageUrl)
                                : null),
                      child: (currentImageUrl == null && _newImageBytes == null)
                          ? const Icon(
                              Icons.person,
                              size: 60,
                              color: Color(0xFF60A5FA),
                            )
                          : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: GestureDetector(
                        onTap: _pickImage,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            color: Color(0xFF3B82F6),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              TextFormField(
                controller: _nameController,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Username',
                  labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
                  filled: true,
                  fillColor: const Color(0xFF1E293B),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  prefixIcon: const Icon(
                    Icons.person_outline,
                    color: Color(0xFF60A5FA),
                  ),
                ),
                validator: (v) => v == null || v.length < 3
                    ? 'Username must be at least 3 characters'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _salaryController,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Salary',
                  labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
                  filled: true,
                  fillColor: const Color(0xFF1E293B),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  prefixIcon: const Icon(
                    Icons.attach_money,
                    color: Color(0xFF60A5FA),
                  ),
                ),
                validator: (v) =>
                    v == null || v.isEmpty ? 'Salary is required' : null,
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _isLoading ? null : _saveChanges,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3B82F6),
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Save Changes',
                        style: TextStyle(fontSize: 16),
                      ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _isLoading ? null : _confirmDeleteAccount,
                icon: const Icon(
                  Icons.delete_forever,
                  color: Color(0xFFEF4444),
                ),
                label: const Text(
                  'Delete Account',
                  style: TextStyle(color: Color(0xFFEF4444)),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  side: const BorderSide(color: Color(0xFFEF4444)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
