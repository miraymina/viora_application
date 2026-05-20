import 'dart:convert';
import 'package:http/http.dart' as http;

class AccountService {
  final String baseUrl = "http://192.168.1.94:5000";

  // =========================
  // REFRESH TOKEN
  // =========================
  Future<String?> refreshToken(String refreshToken) async {
    final response = await http.post(
      Uri.parse("$baseUrl/api/Account/refresh-token"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"refreshToken": refreshToken}),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data["token"]; // new access token
    }

    throw Exception("Refresh token failed");
  }

  // =========================
  // LOGOUT
  // =========================
  Future<void> logout(String refreshToken) async {
    final url = Uri.parse(
        "http://192.168.1.94:5000/api/Account/logout");

    final response = await http.post(
      url,
      headers: {
        "Content-Type": "application/json",
      },
      body: jsonEncode({
        "refreshToken": refreshToken,
      }),
    );

    print("LOGOUT STATUS = ${response.statusCode}");
    print("LOGOUT BODY = ${response.body}");

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception("Logout failed");
    }
  }
}