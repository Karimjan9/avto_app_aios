/// Accept common display formatting, but never pass dial commands or URI
/// parameters from a listing to the phone app.
String? sellerPhoneNumber(String? value) {
  final number = value?.replaceAll(RegExp(r'[\s().-]'), '');
  if (number == null || !RegExp(r'^\+?[0-9]{7,15}$').hasMatch(number)) {
    return null;
  }
  return number;
}
