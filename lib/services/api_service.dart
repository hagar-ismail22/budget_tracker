import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  late Dio _dio;
  static const String _tokenKey = 'accessToken';

  ApiService() {
    _dio = Dio(
      BaseOptions(
        baseUrl: dotenv.env['API_URL'] ?? 'http://localhost:4000',
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        headers: {'Content-Type': 'application/json'},
      ),
    );
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
      ),
    );
  }

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  Future<void> _saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  Future<void> _clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  // تسجيل مستخدم جديد
  Future<Map<String, dynamic>> register({
    required String username,
    required String email,
    required String password,
    required double salary,
    Uint8List? profileImageBytes,
    String? imageFileName,
  }) async {
    try {
      final formData = FormData.fromMap({
        'username': username,
        'email': email,
        'password': password,
        'salary': salary.toString(),
        if (profileImageBytes != null && imageFileName != null)
          'image': MultipartFile.fromBytes(
            profileImageBytes,
            filename: imageFileName,
            contentType: MediaType.parse('image/jpeg'),
          ),
      });
      final response = await _dio.post('/api/auth/register', data: formData);
      return {'success': true, 'message': response.data['message']};
    } on DioException catch (e) {
      String errorMessage = 'Registration failed';
      if (e.response != null && e.response!.data != null) {
        errorMessage = e.response!.data['message'] ?? errorMessage;
      }
      return {'success': false, 'message': errorMessage};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  // تسجيل الدخول
  Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      final response = await _dio.post(
        '/api/auth/login',
        data: {'email': email, 'password': password},
      );
      String? token;
      if (response.data['accessToken'] != null) {
        token = response.data['accessToken'];
      }
      if (token != null && token.isNotEmpty) {
        await _saveToken(token);
      }
      return {'success': true, 'message': response.data['message']};
    } on DioException catch (e) {
      String errorMessage = 'Login failed';
      if (e.response != null && e.response!.data != null) {
        errorMessage = e.response!.data['message'] ?? errorMessage;
      }
      return {'success': false, 'message': errorMessage};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  // جلب بيانات البروفايل
  Future<Map<String, dynamic>> getProfile() async {
    try {
      final token = await _getToken();
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Not authenticated'};
      }
      final response = await _dio.get(
        '/api/user/profile',
        options: Options(headers: {'Authorization': '$token'}),
      );
      return {'success': true, 'data': response.data};
    } on DioException catch (e) {
      String errorMessage = 'Failed to load profile';
      if (e.response != null && e.response!.data != null) {
        errorMessage = e.response!.data['message'] ?? errorMessage;
      }
      return {'success': false, 'message': errorMessage};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  // تحديث الاسم والراتب
  Future<Map<String, dynamic>> updateProfile({
    required String name,
    required double salary,
  }) async {
    try {
      final token = await _getToken();
      if (token == null)
        return {'success': false, 'message': 'Not authenticated'};
      final response = await _dio.put(
        '/api/user/profile',
        data: {'username': name, 'salary': salary},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return {'success': true, 'message': response.data['message']};
    } on DioException catch (e) {
      String msg = e.response?.data['message'] ?? 'Profile update failed';
      return {'success': false, 'message': msg};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  // تحديث الصورة الشخصية
  Future<Map<String, dynamic>> updateProfileImage(
    Uint8List imageBytes,
    String fileName,
  ) async {
    try {
      final token = await _getToken();
      if (token == null)
        return {'success': false, 'message': 'Not authenticated'};
      final formData = FormData.fromMap({
        'image': MultipartFile.fromBytes(
          imageBytes,
          filename: fileName,
          contentType: MediaType.parse('image/jpeg'),
        ),
      });
      final response = await _dio.put(
        '/api/user/profile/image',
        data: formData,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return {'success': true, 'message': response.data['message']};
    } on DioException catch (e) {
      String msg = e.response?.data['message'] ?? 'Image update failed';
      return {'success': false, 'message': msg};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  // حذف الحساب
  Future<Map<String, dynamic>> deleteAccount() async {
    try {
      final token = await _getToken();
      if (token == null)
        return {'success': false, 'message': 'Not authenticated'};
      final response = await _dio.delete(
        '/api/user/account',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      await _clearToken();
      return {'success': true, 'message': response.data['message']};
    } on DioException catch (e) {
      String msg = e.response?.data['message'] ?? 'Account deletion failed';
      return {'success': false, 'message': msg};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  // تسجيل الخروج
  Future<void> logout() async {
    await _clearToken();
  }
}
