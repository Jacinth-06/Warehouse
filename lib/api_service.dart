import 'dart:convert';
import 'package:http/http.dart' as http;

Future<List<double>> fetchPredictions() async {
  final response = await http.post(
    Uri.parse("http://10.0.2.2:5000/predict"), // 🔥 NO NGROK
    headers: {
      "Content-Type": "application/json",
    },
    body: jsonEncode([
      {"Date":"01-10-2025","Store":1,"Weekly_Sales":15000},
      {"Date":"08-10-2025","Store":1,"Weekly_Sales":45000},
      {"Date":"15-10-2025","Store":1,"Weekly_Sales":8000},
      {"Date":"22-10-2025","Store":1,"Weekly_Sales":60000},
      {"Date":"29-10-2025","Store":1,"Weekly_Sales":7000},
      {"Date":"05-11-2025","Store":1,"Weekly_Sales":90000},
      {"Date":"12-11-2025","Store":1,"Weekly_Sales":12000},
      {"Date":"19-11-2025","Store":1,"Weekly_Sales":11110000},
      {"Date":"26-11-2025","Store":1,"Weekly_Sales":15000000},
      {"Date":"03-12-2025","Store":1,"Weekly_Sales":11000000}
    ]),

  );

  final data = jsonDecode(response.body);
  return List<double>.from(data["prediction"]);
}
